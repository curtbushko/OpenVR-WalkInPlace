#!/usr/bin/env bash
# SteamVR invokes this wrapper; wait for a wireless HMD before opening the UI.
set -euo pipefail
umask 077

if [[ $# -lt 2 ]]; then
	printf 'Usage: %s RUNTIME_PROBE COMMAND [ARGS...]\n' "$0" >&2
	exit 2
fi
for tool in date env id mkdir pgrep sleep; do
	command -v "$tool" >/dev/null
done
probe="$1"
shift
if [[ ! -x "$probe" ]]; then
	printf 'WalkInPlace readiness probe is missing: %s\n' "$probe" >&2
	exit 1
fi
log_directory="${XDG_STATE_HOME:-$HOME/.local/state}/OpenVRWalkInPlace"
mkdir -p "$log_directory"
exec >>"$log_directory/autostart.log" 2>&1
printf '\n%s WalkInPlace autostart PID %s\n' "$(date -u +%FT%TZ)" "$$"
printf 'WalkInPlace autostart: waiting for SteamVR and the headset.\n'
while pgrep -u "$(id -u)" -x vrserver >/dev/null; do
	if env -u STEAMVR_APPKEY "$probe"; then
		printf 'WalkInPlace autostart: runtime ready; launching controls.\n'
		exec "$@"
	else
		status=$?
	fi
	if [[ "$status" -ne 75 ]]; then
		printf 'WalkInPlace autostart stopped after a runtime error (%s).\n' "$status" >&2
		exit "$status"
	fi
	sleep 2
done
printf 'WalkInPlace autostart: SteamVR stopped; exiting.\n'
