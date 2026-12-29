#!/usr/bin/env bash
# Exports the Windows build and zips it: "build/YB-Padel 2.2.zip" (contains the group key, so share it only with the group).
cd "$(dirname "$0")"
G="/c/Program Files/Godot/Godot.exe"
[ -f secret.cfg ] || echo "warning: no secret.cfg, so this build has no online play"
rm -rf build/YB-Padel "build/YB-Padel 2.2.zip"; mkdir -p build/YB-Padel; touch build/.gdignore
"$G" --headless --import >/dev/null 2>&1
"$G" --headless --export-release "Windows" "build/YB-Padel/YB Padel.exe" > build/export.log 2>&1
grep -i "error" build/export.log | grep -v "in use at exit\|in use exist at exit" && exit 1      # those two are only Godot tidying up after itself
[ -f "build/YB-Padel/YB Padel.exe" ] || exit 1
cat > "build/YB-Padel/READ ME.txt" <<'T'
YB PADEL
1. Unzip the whole folder first. Keep the .exe and the .dll together.
2. Run "YB Padel.exe". If Windows says it protected your PC, choose More info, then Run anyway.
3. Someone picks "Open the club" and shares the four letters. Everyone else picks "Join with a code".
Do not pass this zip outside the group: it holds our key to the rooms.
T
for n in 1 2 3 4 5; do      # the virus scanner can hold the fresh exe for a moment
	powershell -NoProfile -Command "\$ErrorActionPreference = 'Stop'; Compress-Archive -Force -Path 'build/YB-Padel' -DestinationPath 'build/YB-Padel 2.2.zip'" 2>/dev/null && break
	sleep 3
done
"$G" --headless -s tools/mechanics.gd 2>&1 | grep "hidden mechanics\|ERROR"      # the owner's page of rules nobody sees, next to the build and not in the zip
ls -la "build/YB-Padel 2.2.zip"
