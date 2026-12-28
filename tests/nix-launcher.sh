#!/usr/bin/env bash
# Test launch environment isolation without starting SteamVR or the overlay.
set -euo pipefail

for tool in bash chmod cp dirname grep mkdir mktemp mv; do
	command -v "$tool" >/dev/null
done
repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp_dir="$(mktemp -d)"
cleanup() {
	mkdir -p "$repo_dir/build/test-trash"
	mv -- "$tmp_dir" "$repo_dir/build/test-trash/"
}
trap cleanup EXIT
fixture="$tmp_dir/repo with spaces"
mkdir -p "$fixture/linux" "$fixture/package/nix/overlay" "$fixture/build/client_overlay" "$tmp_dir/bin"
cp "$repo_dir/linux/run-nix-overlay.sh" "$repo_dir/linux/launch-nix-overlay.sh" "$fixture/linux/"

cat >"$tmp_dir/bin/nix" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "$1" == develop && "$2" == "path:$EXPECT_REPO" && "$3" == --command ]]
for name in LD_LIBRARY_PATH LD_PRELOAD QT_PLUGIN_PATH QT_QPA_PLATFORM_PLUGIN_PATH QML2_IMPORT_PATH FONTCONFIG_FILE FONTCONFIG_PATH QT_QPA_PLATFORMTHEME; do
    [[ ! -v "$name" ]]
done
shift 3
exec "$@"
MOCK
cat >"$fixture/package/nix/overlay/OpenVR-WalkInPlaceOverlay.bin" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "$QT_QPA_PLATFORM" == xcb && "$QT_STYLE_OVERRIDE" == Fusion ]]
[[ "$STEAMVR_APPKEY" == pottedmeat7.vrwalkinplace ]]
[[ ! -v QT_QPA_PLATFORMTHEME ]]
[[ "$PWD" == "$EXPECT_CWD" ]]
[[ "$#" == 2 && "$1" == --test && "$2" == 'argument with spaces' ]]
printf 'Launch environment verified\n'
MOCK
chmod +x "$tmp_dir/bin/nix" "$fixture/package/nix/overlay/OpenVR-WalkInPlaceOverlay.bin"
export PATH="$tmp_dir/bin:$PATH" EXPECT_REPO="$fixture"
export QT_QPA_PLATFORM='wayland;xcb' QT_STYLE_OVERRIDE=kvantum QT_QPA_PLATFORMTHEME=qt5ct
export FONTCONFIG_FILE=/host/fonts.conf FONTCONFIG_PATH=/host/fonts
export QT_PLUGIN_PATH=/host/qt QT_QPA_PLATFORM_PLUGIN_PATH=/host/qt QML2_IMPORT_PATH=/host/qml
export LD_LIBRARY_PATH=/host/libs
export EXPECT_CWD="$fixture/package/nix/overlay"
bash "$fixture/linux/run-nix-overlay.sh" --test 'argument with spaces'

mv "$fixture/package/nix/overlay/OpenVR-WalkInPlaceOverlay.bin" "$fixture/build/client_overlay/OpenVR-WalkInPlaceOverlay"
export EXPECT_CWD="$fixture/build/client_overlay"
bash "$fixture/linux/run-nix-overlay.sh" --test 'argument with spaces'

mv "$fixture/build/client_overlay/OpenVR-WalkInPlaceOverlay" "$tmp_dir/saved-binary"
if bash "$fixture/linux/run-nix-overlay.sh" >"$tmp_dir/missing.out" 2>&1; then
	printf 'Expected a missing binary error\n' >&2
	exit 1
fi
grep -q 'Overlay binary not found' "$tmp_dir/missing.out"
printf 'Nix launcher checks passed\n'
