#include <metal_stdlib>
using namespace metal;

// Moving water for the close-in chart. Use as a colorEffect on the water mask (white = open water).
// `color.a * color.r` is the mask, so nothing is drawn on land. Returns a premultiplied overlay.
//   half   : half the chart window, points
//   origin : chart point under the middle of the window (48.5 to a nautical mile), y down
//   zoom   : the chart's zoom; the waves are locked to the chart and grow with it
//   fine   : 0 = waves of length lambda, 1 = a finer set half as long, for close in
//   toward : unit vector the wind blows toward, y down
//   lambda : main wavelength, points
//   gain   : wave strength; t : real seconds; caps : whitecaps 0...1; fade : 1 close in, 0 zoomed out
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

[[ stitchable ]] half4 sea(float2 p, half4 color, float2 halfSize, float2 origin, float zoom, float fine, float2 toward,
                           float lambda, float gain, float t, float caps, float fade, texture2d<half> tile) {
    float mask = color.r * fade;
    if (mask < 0.004) return half4(0);
    float2 chart = (p - halfSize) / zoom + origin, wave = float2(0);
    if (fine < 1.0) wave += (1.0 - fine) * waves(chart, toward, lambda, gain, t, caps, mask, tile);
    if (fine > 0.0) wave += fine * waves(chart, toward, lambda * 0.5, gain, t * 0.7071, caps, mask, tile);     // the same beat as the long waves
    float v = wave.x, cap = wave.y, dark = max(-v, 0.0) * 1.3;
    float3 rgb = float3(0, 0.20, 0.35) * dark + float3(0.90, 0.87, 0.76) * max(v, 0.0);
    return half4(half3(mix(rgb, float3(0.985, 0.985, 0.975), cap)), half(mix(dark, 1.0, cap)));
}
