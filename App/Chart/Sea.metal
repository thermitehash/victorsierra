#include <metal_stdlib>
using namespace metal;

// Moving water for the close-in chart. Use as a colorEffect on the water mask (white = open water).
// `color.a * color.r` is the mask, so nothing is drawn on land. Returns a premultiplied overlay.
//   half   : half the chart window, points
//   origin : chart point under the middle of the window (48.5 to a nautical mile), y down
//   zoom   : the chart's zoom; the waves are locked to the chart and grow with it
//   fine   : 0 = waves of length lambda, 1 = a finer set half as long, 2 = half as long again, and so on, for closer and closer in
//   grid   : chart point of the field's first place, points from one place to the next, places in a row
//   field  : three for each place: the wind in knots, x and y down, and the waves in feet
//   t      : real seconds; fade : 1 close in, 0 zoomed out
// Waves run in one of 24 directions and one of 7 lengths (lambda, points). Where the wind turns or the sea grows, one set fades into the next.
// So no set is ever bent or stretched, and none slides when the weather changes.
static float2 waves(float2 chart, float2 toward, float lambda, float gain, float t, float caps, float mask, texture2d<half> tile) {
    constexpr sampler s(filter::linear, address::repeat, coord::normalized);
    float2 q = chart / lambda * 32.0;                                              // tile pixels, 32 to a wave
    float a = dot(q, toward), b = dot(q, float2(-toward.y, toward.x));
    float run = 0.28 * sqrt(9.0 / lambda) * 32.0 * t;                              // about 2.5 points a second at zoom 1
    const float c = 0.91355, n = 0.40674;                                          // 24 degrees
    float r = tile.sample(s, float2(a - run * c,        b - run * n) / 1024.0).r;
    float g = tile.sample(s, float2(a - run * c * 1.07, b + run * n * 1.07) / 1024.0).g;
    float h = tile.sample(s, float2(a - run * 0.62,     b) / 1024.0).b;
    float3 w = (float3(r, g, h) * 255.0 - 128.0) / 36.0;
    float gust = 0.95 + 0.40 * sin(a * 0.021 - run * 0.012 + 1.7 * sin(b * 0.013)) * sin(b * 0.017 + 0.9 * sin(a * 0.009) + 1.0);
    float lit = dot(toward, float2(0.55, 0.83));
    lit = (lit >= 0 ? 1.0 : -1.0) * (0.55 + 0.45 * abs(lit));
    float v = clamp((0.72 * w.x + 0.72 * w.y + 0.26 * w.z) * gust * lit * gain * 0.042, -0.19, 0.17) * mask;
    float cap = caps * smoothstep(2.7, 3.6, (w.x + w.y) * 0.8 * gust) * smoothstep(0.2, 1.2, w.z) * 0.6 * mask;
    return float2(v, cap);
}

// Mostly one set, with a short stretch between two.
static float between(float x) { return smoothstep(0.3, 0.7, x); }

static float2 sets(float2 chart, float turn, float size, float gain, float t, float caps, float mask, float scale, texture2d<half> tile) {
    float d = floor(turn), l = floor(size), dk = between(turn - d), lk = between(size - l), all = 0.0;
    float2 sum = float2(0);
    for (int i = 0; i < 2; i++) for (int j = 0; j < 2; j++) {
        float w = (i ? dk : 1.0 - dk) * (j ? lk : 1.0 - lk);
        if (w < 0.01) continue;
        float a = (d + i) * M_PI_F / 12.0, lambda = 7.5 + 0.75 * (l + j);
        float2 one = waves(chart, float2(cos(a), sin(a)), lambda * scale, gain, t * sqrt(scale), caps, mask, tile);      // the same beat as the long waves
        sum += w * one; all += w * w;
    }
    return float2(sum.x / sqrt(max(all, 0.01)), sum.y);                            // two sets at half strength look flatter than one
}

[[ stitchable ]] half4 sea(float2 p, half4 color, float2 halfSize, float2 origin, float zoom, float fine, float4 grid, device const float *field, int count,
                           float t, float fade, texture2d<half> tile) {
    float mask = color.r * fade;
    if (mask < 0.004) return half4(0);
    float2 chart = (p - halfSize) / zoom + origin;
    int across = max(int(grid.w), 2), down = max(count / 3 / across, 2);
    float2 at = clamp((chart - grid.xy) / grid.z, float2(0), float2(across - 1.001, down - 1.001));
    int2 c = int2(at); float2 k = at - float2(c);
    float3 here = float3(0);
    for (int j = 0; j < 2; j++) for (int i = 0; i < 2; i++) {
        int n = min(((c.y + j) * across + c.x + i) * 3, count - 3);
        here += (i ? k.x : 1.0 - k.x) * (j ? k.y : 1.0 - k.y) * float3(field[n], field[n + 1], field[n + 2]);
    }
    // Weather. Tuned by eye at 3 ft and 15 kt (GUESS).
    float feet = here.z, turn = length(here.xy) < 0.01 ? 0.0 : fract(atan2(here.y, here.x) / (2.0 * M_PI_F) + 1.0) * 24.0;
    float size = clamp(0.5 * feet, 0.0, 4.5) / 0.75, gain = min(0.25 + 0.25 * feet, 1.6), caps = smoothstep(11.0, 25.0, length(here.xy));
    float2 wave = float2(0);
    float level = floor(fine), part = fine - level;
    if (part < 1.0) wave += (1.0 - part) * sets(chart, turn, size, gain, t, caps, mask, exp2(-level), tile);
    if (part > 0.0) wave += part * sets(chart, turn, size, gain, t, caps, mask, exp2(-level - 1.0), tile);
    float v = clamp(wave.x, -0.19, 0.17), cap = wave.y, dark = max(-v, 0.0) * 1.3;
    float3 rgb = float3(0, 0.20, 0.35) * dark + float3(0.90, 0.87, 0.76) * max(v, 0.0);
    return half4(half3(mix(rgb, float3(0.985, 0.985, 0.975), cap)), half(mix(dark, 1.0, cap)));
}
