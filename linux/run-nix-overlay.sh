#!/usr/bin/env bash
# Launch the repository-local Nix install, or the CMake development build.
set -euo pipefail

if ! command -v nix >/dev/null 2>&1; then
	printf 'Nix is required to launch this development install.\n' >&2
	exit 1
fi

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
binary="$repo_dir/package/nix/overlay/OpenVR-WalkInPlaceOverlay.bin"
if [[ ! -x "$binary" ]]; then
	binary="$repo_dir/build/client_overlay/OpenVR-WalkInPlaceOverlay"
fi
if [[ ! -x "$binary" ]]; then
	printf 'Overlay binary not found. Build it with the CMake commands in Readme.md.\n' >&2
	exit 1
fi

# Steam and desktop settings must not override the pinned Qt/font libraries.
unset LD_LIBRARY_PATH LD_PRELOAD QT_PLUGIN_PATH QT_QPA_PLATFORM_PLUGIN_PATH QML2_IMPORT_PATH
unset FONTCONFIG_FILE FONTCONFIG_PATH QT_QPA_PLATFORMTHEME
cd -- "$repo_dir"
if [[ "${1:-}" == -autostart ]]; then
	shift
	exec nix develop "path:$repo_dir" --command bash "$repo_dir/linux/autostart.sh" \
		"$(dirname -- "$binary")/openvr-walkinplace-runtime-ready" \
		bash "$repo_dir/linux/launch-nix-overlay.sh" "$binary" "$@"
fi
exec nix develop "path:$repo_dir" --command bash "$repo_dir/linux/launch-nix-overlay.sh" "$binary" "$@"
