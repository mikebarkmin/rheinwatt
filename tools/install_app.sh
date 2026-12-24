#!/bin/sh
# Makes an app of the game and puts it into the menu of the desktop, for this user only. Run it again after changes.
#   sh tools/install_app.sh              build, check and install
#   sh tools/install_app.sh --remove     take the app away again; rides and settings stay
# The app runs with the installed Godot. Your own GPX files go to the folder "routes" or, for private ones, "my_rides" next to the
# saved rides (~/.local/share/godot/app_userdata/Cycloride); the project's my_rides is linked there, never packed.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
data=${XDG_DATA_HOME:-$HOME/.local/share}
bin=${CYCLORIDE_BIN:-$HOME/.local/bin}
app=$data/cycloride
saved=$data/godot/app_userdata/Cycloride
menu=$data/applications/cycloride.desktop
icon=$data/icons/hicolor/scalable/apps/cycloride.svg

if [ "${1:-}" = "--remove" ]; then
	rm -f "$app/cycloride.pck" "$bin/cycloride" "$menu" "$icon"
	if [ -L "$saved/my_rides" ]; then rm -f "$saved/my_rides"; fi
	rmdir "$app" 2>/dev/null || true
	echo "Removed. Rides and settings are still in $saved"
	exit 0
fi

command -v godot >/dev/null || { echo "Godot 4.7 or newer is needed (command: godot)"; exit 1; }
command -v uv >/dev/null || echo "Note: without uv (https://docs.astral.sh/uv) the app runs, but finds no sensors."
work=$(mktemp -d)
trap 'rm -f "$work/cycloride.pck" "$work/log"; rmdir "$work"' EXIT
echo "Packing ..."
godot --headless --path "$here" --import >"$work/log" 2>&1 || { cat "$work/log"; exit 1; }
godot --headless --path "$here" --export-pack Linux "$work/cycloride.pck" >"$work/log" 2>&1 || { cat "$work/log"; exit 1; }
cd "$work"      # in the project's folder Godot would find there what the package lacks
godot --headless --main-pack "$work/cycloride.pck" -s "$here/tools/check_app.gd" 2>&1 | grep '^ok\|FAIL\|ERROR' || true
godot --headless --main-pack "$work/cycloride.pck" -s "$here/tools/check_app.gd" >/dev/null 2>&1 || { echo "Not installed."; exit 1; }

mkdir -p "$app" "$bin" "$(dirname "$menu")" "$(dirname "$icon")" "$saved"
cp "$work/cycloride.pck" "$app/new.pck"
mv "$app/new.pck" "$app/cycloride.pck"
cp "$here/icon.svg" "$icon"
cat >"$bin/cycloride" <<END
#!/bin/sh
# made by tools/install_app.sh
exec godot --main-pack "$app/cycloride.pck" "\$@"
END
chmod +x "$bin/cycloride"
cat >"$menu" <<END
[Desktop Entry]
Type=Application
Name=Cycloride
GenericName=Indoor cycling
GenericName[de]=Radfahren drinnen
Comment=Ride through Düsseldorf with your own power
Comment[de]=Mit eigener Kraft durch Düsseldorf fahren
Exec="$bin/cycloride"
Icon=cycloride
Categories=Game;SportsGame;
Keywords=bike;cycling;training;Rad;Fahrrad;Training;
StartupWMClass=Cycloride
Terminal=false
END
if [ -d "$here/my_rides" ] && [ ! -e "$saved/my_rides" ]; then ln -s "$here/my_rides" "$saved/my_rides"; fi
if command -v update-desktop-database >/dev/null; then update-desktop-database "$(dirname "$menu")" 2>/dev/null || true; fi
if command -v gtk-update-icon-cache >/dev/null; then gtk-update-icon-cache -q -t "$data/icons/hicolor" 2>/dev/null || true; fi
echo "Installed: $menu ($(du -h "$app/cycloride.pck" | cut -f1)). Start it from the app menu or with: cycloride"
