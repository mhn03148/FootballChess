#!/bin/bash
## 축구 보드게임 실행 스크립트 — Finder에서 더블클릭하면 게임 창이 뜹니다
APP=$(ls -d ~/Applications/Godot.app ~/Downloads/Godot.app /Applications/Godot.app 2>/dev/null | head -1)
if [ -z "$APP" ]; then echo "Godot.app을 찾지 못했습니다"; read -n 1 -s; exit 1; fi
exec "$APP/Contents/MacOS/Godot" --path "$(cd "$(dirname "$0")" && pwd)"
