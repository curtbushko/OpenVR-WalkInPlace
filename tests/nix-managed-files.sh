#!/usr/bin/env bash
set -euo pipefail

helper="${1:?Expected the managed-file helper path}"
for tool in bash chmod cmp dirname find grep ln mkdir mktemp mv stat wc; do
	command -v "$tool" >/dev/null
done
root="$(mktemp -d "${TMPDIR:-/tmp}/wip-managed-files.XXXXXX")"
cleanup() { mv -- "$root" "$root.finished"; }
trap cleanup EXIT
source_file="$root/declaration.ini"
target="$root/home with spaces/config/OpenVRWalkInPlace.ini"
state="$root/home with spaces/state/last.ini"
backups="$root/backups outside application paths"
printf 'gameType=4\nwipEnabled=false\n' >"$source_file"
chmod 444 "$source_file"

bash "$helper" "$source_file" "$target" "$state" "$backups"
cmp "$source_file" "$target"
[[ "$(stat -c %a "$target")" == 600 ]]
printf 'app-edited-settings\n' >"$target"
bash "$helper" "$source_file" "$target" "$state" "$backups"
grep -qx app-edited-settings "$target"
[[ ! -e "$backups" ]]

chmod 644 "$source_file"
printf 'updated Nix declaration\n' >"$source_file"
bash "$helper" "$source_file" "$target" "$state" "$backups"
cmp "$source_file" "$target"
[[ "$(find "$backups" -type f | wc -l)" -eq 1 ]]
grep -r -q app-edited-settings "$backups"

mv "$target" "$root/app-removed-target"
bash "$helper" "$source_file" "$target" "$state" "$backups"
cmp "$source_file" "$target"

mkdir "$root/link-app"
ln -s "$target" "$root/link-app/symlink.ini"
if bash "$helper" "$source_file" "$root/link-app/symlink.ini" "$root/link.state" "$backups" >"$root/error" 2>&1; then
	printf 'Expected symlink destination rejection\n' >&2
	exit 1
fi
[[ -L "$root/link-app/symlink.ini" ]]
grep -q 'Refusing to replace a symlink' "$root/error"

if bash "$helper" "$root/missing-source" "$root/unused/file" "$root/unused/state" "$backups" >"$root/error" 2>&1; then
	printf 'Expected unreadable source rejection\n' >&2
	exit 1
fi
[[ ! -e "$root/unused" ]]

if bash "$helper" "$source_file" "$target" "$state" "$(dirname -- "$target")/backups" >"$root/error" 2>&1; then
	printf 'Expected backup directory inside application directory rejection\n' >&2
	exit 1
fi

mkdir "$root/bin"
printf '#!%s\nexit 0\n' "$(command -v bash)" >"$root/bin/pgrep"
chmod +x "$root/bin/pgrep"
if PATH="$root/bin:$PATH" bash "$helper" "$source_file" "$root/guarded/file" "$root/guarded/state" "$backups" OpenVR-WalkInPl >"$root/error" 2>&1; then
	printf 'Expected running-app guard rejection\n' >&2
	exit 1
fi
grep -q 'Close WalkInPlace' "$root/error"
[[ ! -e "$root/guarded" ]]
printf '#!%s\nexit 1\n' "$(command -v bash)" >"$root/bin/pgrep"
PATH="$root/bin:$PATH" bash "$helper" "$source_file" "$root/guarded/file" "$root/guarded/state" "$backups" OpenVR-WalkInPl

printf 'recorded by app\n' >"$root/unmanaged.csv"
bash "$helper" "$source_file" "$root/models/default.csv" "$root/state/model" "$backups"
grep -qx 'recorded by app' "$root/unmanaged.csv"
printf 'Writable settings/model lifecycle checks passed\n'
