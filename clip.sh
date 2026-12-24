#!/usr/bin/env bash
# Records the mechanics tour (shot clip) to build/mechanics.mp4. Needs ffmpeg.
cd "$(dirname "$0")"; mkdir -p build
"/c/Program Files/Godot/Godot.exe" --write-movie build/clip.avi --fixed-fps 60 -- shot clip > build/clip.log 2>&1
grep "CLIP\|SCRIPT ERROR\|TIMEOUT" build/clip.log
ffmpeg -y -loglevel error -i build/clip.avi -vf scale=1280:-2 -c:v libx264 -crf 26 -preset medium -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart build/mechanics.mp4 && rm build/clip.avi
ls -la build/mechanics.mp4
