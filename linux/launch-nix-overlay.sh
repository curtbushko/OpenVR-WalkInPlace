#!/usr/bin/env bash
# Internal launcher: run inside the pinned Nix shell via run-nix-overlay.sh.
set -euo pipefail

binary="${1:?Expected the absolute overlay binary path}"
shift
if [[ ! -x "$binary" ]]; then
	printf 'Overlay binary is not executable: %s\n' "$binary" >&2
	exit 1
fi

# The overlay uses desktop OpenGL; XWayland avoids a dependency on native Wayland.
export QT_QPA_PLATFORM=xcb
export QT_STYLE_OVERRIDE=Fusion
# The registered executable is a wrapper, but OpenVR sees the .bin process.
# Use SteamVR's canonical app key so the launcher and live panel share an app.
export STEAMVR_APPKEY=pottedmeat7.vrwalkinplace
unset QT_QPA_PLATFORMTHEME
cd -- "$(dirname -- "$binary")"
exec "$binary" "$@"
