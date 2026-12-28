#!/usr/bin/env bash
set -euo pipefail

helper="${1:?Expected autostart helper path}"
for tool in bash cat chmod grep mkdir mktemp mv; do
	command -v "$tool" >/dev/null
done
root="$(mktemp -d "${TMPDIR:-/tmp}/wip-autostart.XXXXXX")"
cleanup() { mv -- "$root" "$root.finished"; }
trap cleanup EXIT
mkdir "$root/bin"
bash_path="$(command -v bash)"
printf '#!%s\nexit 0\n' "$bash_path" >"$root/bin/pgrep"
printf '#!%s\nexit 0\n' "$bash_path" >"$root/bin/sleep"
cat >"$root/probe-body" <<'PROBE'
set -euo pipefail
[[ ! -v STEAMVR_APPKEY ]]
if [[ ! -e "$PROBE_MARKER" ]]; then
    printf 'attempt\n' > "$PROBE_MARKER"
    exit 75
fi
exit 0
PROBE
printf '#!%s\n' "$bash_path" >"$root/probe"
cat "$root/probe-body" >>"$root/probe"
# Variables below are expanded by the generated target, not this test.
# shellcheck disable=SC2016
printf '#!%s\nprintf "%%s\\n" "$STEAMVR_APPKEY" "$@" > "$CAPTURE"\n' "$bash_path" >"$root/target"
chmod +x "$root/bin/pgrep" "$root/bin/sleep" "$root/probe" "$root/target"
export PATH="$root/bin:$PATH" PROBE_MARKER="$root/attempt" CAPTURE="$root/capture"
export STEAMVR_APPKEY=pottedmeat7.vrwalkinplace XDG_STATE_HOME="$root/state"
bash "$helper" "$root/probe" "$root/target" -desktop
[[ -f "$PROBE_MARKER" ]]
grep -qx pottedmeat7.vrwalkinplace "$CAPTURE"
grep -qx -- -desktop "$CAPTURE"

mv "$CAPTURE" "$root/first-capture"
printf '#!%s\nexit 1\n' "$bash_path" >"$root/probe"
if bash "$helper" "$root/probe" "$root/target"; then
	printf 'Expected a fatal probe failure\n' >&2
	exit 1
fi
[[ ! -e "$CAPTURE" ]]
printf '#!%s\nexit 1\n' "$bash_path" >"$root/bin/pgrep"
bash "$helper" "$root/probe" "$root/target"
[[ ! -e "$CAPTURE" ]]
printf 'SteamVR readiness/autostart checks passed\n'
