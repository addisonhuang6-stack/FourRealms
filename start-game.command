#!/bin/zsh
project_dir="$(cd -- "$(dirname -- "$0")" && pwd)"
engine_path="$(command -v godot 2>/dev/null)"
if [[ -z "$engine_path" ]]; then
  for app_path in /Applications/Godot.app "$HOME/Applications/Godot.app"; do
    if [[ -x "$app_path/Contents/MacOS/Godot" ]]; then engine_path="$app_path/Contents/MacOS/Godot"; break; fi
  done
fi
if [[ -z "$engine_path" ]]; then
  while IFS= read -r app_path; do
    if [[ -x "$app_path/Contents/MacOS/Godot" ]]; then engine_path="$app_path/Contents/MacOS/Godot"; break; fi
  done < <(/usr/bin/mdfind 'kMDItemFSName == "Godot.app"')
fi
if [[ -z "$engine_path" ]]; then
  engine_path="$(/bin/ps -axo comm= | /usr/bin/awk '/Godot.app\/Contents\/MacOS\/Godot$/ {print; exit}' | /usr/bin/sed 's/^[[:space:]]*//')"
fi
if [[ -n "$engine_path" && -x "$engine_path" ]]; then
  "$engine_path" --headless --editor --import --path "$project_dir" >/dev/null 2>&1
  exec "$engine_path" --path "$project_dir"
fi
print 'Godot was not found. Import project.godot from this folder in Godot 4.7.2, then press F5.'
read -r '?Press Enter to close.'
