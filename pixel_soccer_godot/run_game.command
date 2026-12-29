#!/bin/bash
## 축구 보드게임 실행 스크립트 — Finder에서 더블클릭하면 게임 창이 뜹니다
APP=$(ls -d ~/Applications/Godot.app ~/Downloads/Godot.app /Applications/Godot.app 2>/dev/null | head -1)
if [ -z "$APP" ]; then echo "Godot.app을 찾지 못했습니다"; read -n 1 -s; exit 1; fi
DIR="$(cd "$(dirname "$0")" && pwd)"
## v0.8.27: 새 에셋 PNG를 먼저 임포트 (.import 생성 — 없으면 런타임 load() 실패)
"$APP/Contents/MacOS/Godot" --headless --import --path "$DIR" >/dev/null 2>&1
exec "$APP/Contents/MacOS/Godot" --path "$DIR"
