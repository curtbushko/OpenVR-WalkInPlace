#!/usr/bin/env bash
# Keep a writable application file in sync when its Nix declaration changes.
set -euo pipefail

if [[ $# -lt 4 || $# -gt 5 ]]; then
	printf 'Usage: %s SOURCE DESTINATION LAST_DECLARED BACKUP_DIRECTORY [PROCESS_NAME]\n' "$0" >&2
	exit 2
fi
for tool in basename chmod cmp cp date dirname id mkdir mktemp mv realpath; do
	command -v "$tool" >/dev/null
done
source_file="$1"
target="$2"
state_file="$3"
backup_directory="$4"
process_name="${5:-}"
target_directory="$(realpath -m -- "$(dirname -- "$target")")"
backup_directory="$(realpath -m -- "$backup_directory")"
if [[ "$backup_directory" == "$target_directory" || "$backup_directory" == "$target_directory/"* ]]; then
	printf 'Backup directory must be outside the active file directory: %s\n' "$backup_directory" >&2
	exit 1
fi

if [[ ! -f "$source_file" || ! -r "$source_file" ]]; then
	printf 'Managed source is not readable: %s\n' "$source_file" >&2
	exit 1
fi
if [[ -L "$target" || -L "$state_file" ]]; then
	printf 'Refusing to replace a symlink. Stop managing this file with home.file/xdg.configFile first: %s\n' "$target" >&2
	exit 1
fi
if [[ -e "$target" && ! -f "$target" ]]; then
	printf 'Managed destination is not a regular file: %s\n' "$target" >&2
	exit 1
fi
if [[ -f "$target" && -f "$state_file" ]] && cmp -s "$source_file" "$state_file"; then
	# Preserve app edits when the declarative input has not changed.
	exit 0
fi
if [[ -n "$process_name" ]]; then
	command -v pgrep >/dev/null
	if pgrep -u "$(id -u)" -x "$process_name" >/dev/null; then
		printf 'Close WalkInPlace before applying changed settings/models. File left unchanged: %s\n' "$target" >&2
		exit 1
	fi
fi

umask 077
temporary_files=()
cleanup() {
	for file in "${temporary_files[@]}"; do
		if [[ -f "$file" ]]; then
			mkdir -p "$backup_directory/unfinished-writes"
			mv -- "$file" "$backup_directory/unfinished-writes/"
		fi
	done
}
trap cleanup EXIT

mkdir -p "$(dirname -- "$target")" "$(dirname -- "$state_file")"
if [[ -f "$target" ]] && ! cmp -s "$source_file" "$target"; then
	mkdir -p "$backup_directory"
	backup="$(mktemp -d "$backup_directory/nix-$(date -u +%Y%m%dT%H%M%SZ)-XXXXXX")"
	cp -p -- "$target" "$backup/$(basename -- "$target")"
	printf 'Backed up writable file to %s\n' "$backup"
fi
for destination in "$target" "$state_file"; do
	temporary="$(mktemp "$destination.nix-XXXXXX")"
	temporary_files+=("$temporary")
	cp -- "$source_file" "$temporary"
	chmod 600 "$temporary"
	mv -T -- "$temporary" "$destination"
done
printf 'Updated writable file: %s\n' "$target"
