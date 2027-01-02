#!/bin/sh
# Draw and pack the chart of a place away from Ludington, once place_grid.py has made its grid and PLACE-marks.json is written.
# Usage: add_place.sh PLACE WORK_DIR FONT_DIR      (from the top of the repository; about a minute)
set -e
P=$1; W=$2; F=$3; A=App/Resources/Art; T=$(dirname "$0"); rm -rf "$W/out"; mkdir -p "$W/out"
python3 "$T/make_chart.py" "$W" "$F" "$W/out"; python3 "$T/make_chart.py" "$W" "$F" "$W/out" close
cd "$W/out"; mv chart-whole.jpg "$P-chart-0-0-0.jpg"; rm -f rose.png; for f in chart-* soundings.json water-mask.png; do mv "$f" "$P-$f"; done; cd - > /dev/null
python3 "$T/pack_sea.py" "$W" "$W/out"
rm -f "$A/$P"-*; cp "$W/out/$P"-* "$A/"; du -ch "$A/$P"-* | tail -1
