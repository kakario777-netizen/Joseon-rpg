#!/bin/bash
# 빠른 확인 캡처 (디아블로 프로젝트와 같은 방식): 이 작업 공간에서 고도를 직접 실행해 30초 안에 화면 저장
#   tools/capture.sh [출력.png] [가로x세로]
OUT=${1:-/tmp/claude-0/shot.png}; RES=${2:-540x1110}; W=${RES%x*}; H=${RES#*x}
GD=${GODOT:-/tmp/claude-0/godot/Godot_v4.3-stable_linux.x86_64}
if [ ! -x "$GD" ]; then
  mkdir -p "$(dirname "$GD")"
  curl -sSL -o /tmp/claude-0/godot/g.zip https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip && (cd /tmp/claude-0/godot && unzip -oq g.zip)
fi
cd "$(dirname "$0")/../godot"
[ -d .godot ] || timeout 300 $GD --headless --import --path . > /dev/null 2>&1
timeout 120 xvfb-run -a -s "-screen 0 $((W+64))x$((H+64))x24" $GD --rendering-method gl_compatibility --path . --resolution $RES -- --screenshot $OUT 2>&1 | grep -E "shot:|SCRIPT ERROR" -A2
