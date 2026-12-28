#!/usr/bin/env python3
"""Register the owned app manifest/autolaunch flag without replacing other apps."""

import argparse
import datetime
import json
import os
from pathlib import Path
import shutil
import tempfile

APP_KEY = "pottedmeat7.vrwalkinplace"


def steamvr_running():
    for process in Path("/proc").iterdir():
        if not process.name.isdigit():
            continue
        try:
            if process.stat().st_uid == os.getuid() and (process / "comm").read_text().strip() == "vrserver":
                return True
        except (OSError, PermissionError):
            continue
    return False


def read_json(path, default=None):
    if not path.exists():
        return {} if default is None else default
    with path.open() as source:
        value = json.load(source)
    if not isinstance(value, dict):
        raise ValueError(f"Expected a JSON object: {path}")
    return value


def register(source_manifest, registry, data_directory, backup_directory,
             auto_start=True, desktop=True, allow_missing=False):
    source_manifest, registry, data_directory, backup_directory = map(
        Path, (source_manifest, registry, data_directory, backup_directory))
    if not registry.is_file():
        if allow_missing:
            print("SteamVR registration deferred: start SteamVR once, close it, then reapply Home Manager.")
            return False
        raise ValueError(f"OpenVR registry is missing: {registry}")
    paths = read_json(registry)
    if not paths.get("config") or not isinstance(paths["config"][0], str):
        raise ValueError(f"OpenVR registry has no SteamVR config path: {registry}")
    steam_config = Path(paths["config"][0])
    if not steam_config.is_absolute():
        raise ValueError("SteamVR config path must be absolute")
    app_registry = steam_config / "appconfig.json"
    manifest = read_json(source_manifest)
    apps = manifest.get("applications", [])
    if (not isinstance(apps, list) or len(apps) != 1 or not isinstance(apps[0], dict)
            or apps[0].get("app_key") not in (APP_KEY, "pottedmeat7.VRWalkInPlace")):
        raise ValueError("Source manifest must contain only the WalkInPlace application")
    executable = Path(apps[0].get("binary_path_linux", ""))
    if not executable.is_absolute() or not executable.is_file() or not os.access(executable, os.X_OK):
        raise ValueError(f"Registered launcher must be an executable absolute path: {executable}")
    apps[0]["app_key"] = APP_KEY
    apps[0]["binary_path"] = str(executable)
    apps[0]["working_directory"] = str(executable.parent)
    if desktop:
        apps[0]["arguments"] = "-desktop"
    else:
        apps[0].pop("arguments", None)
    target_manifest = data_directory / "manifest.vrmanifest"
    applications = read_json(app_registry)
    old_paths = applications.get("manifest_paths", [])
    if not isinstance(old_paths, list) or not all(isinstance(p, str) for p in old_paths):
        raise ValueError(f"Unexpected manifest_paths in {app_registry}")
    kept = []
    for name in old_paths:
        candidate = Path(name)
        if candidate == target_manifest:
            continue
        try:
            candidate_apps = read_json(candidate).get("applications", [])
        except (OSError, ValueError):
            kept.append(name)
            continue
        if not isinstance(candidate_apps, list) or not all(isinstance(a, dict) for a in candidate_apps):
            kept.append(name)
            continue
        matching = [a for a in candidate_apps if str(a.get("app_key", "")).lower() == APP_KEY]
        if matching and len(matching) != len(candidate_apps):
            raise ValueError(f"WalkInPlace shares a manifest with other apps; separate it first: {candidate}")
        if not matching:
            kept.append(name)
    applications["manifest_paths"] = kept + [str(target_manifest)]
    config_directory = steam_config / "vrappconfig"
    canonical = config_directory / f"{APP_KEY}.vrappconfig"
    legacy = sorted(p for p in config_directory.glob("*.vrappconfig")
                    if p.name.lower() == canonical.name and p != canonical)
    app_settings = read_json(canonical) if canonical.exists() else read_json(legacy[0]) if legacy else {}
    app_settings["autolaunch"] = auto_start
    changes = [(p, value) for p, value in [
        (target_manifest, manifest), (canonical, app_settings), (app_registry, applications)
    ] if not p.exists() or read_json(p) != value]
    if not changes and not legacy:
        print("SteamVR WalkInPlace registration is already current.")
        return False
    if steamvr_running():
        raise ValueError("Close SteamVR before updating its app registration; no files were changed")
    backup_root = backup_directory.resolve()
    for root in (steam_config, registry.parent, data_directory):
        if backup_root == root.resolve() or root.resolve() in backup_root.parents:
            raise ValueError("Backup directory must be outside SteamVR/application lookup directories")
    for path, _ in changes:
        if path.is_symlink():
            raise ValueError(f"Refusing to replace another manager's symlink: {path}")
    backup_directory.mkdir(parents=True, exist_ok=True)
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    archive = Path(tempfile.mkdtemp(prefix=f"steamvr-registration-{stamp}-", dir=backup_directory))
    for path, _ in changes:
        if path.exists():
            shutil.copy2(path, archive / path.name)
    for path, value in changes:
        path.parent.mkdir(parents=True, exist_ok=True)
        fd, temporary = tempfile.mkstemp(prefix=f".{path.name}.nix-", dir=path.parent)
        try:
            with os.fdopen(fd, "w") as output:
                json.dump(value, output, indent=2)
                output.write("\n")
                output.flush()
                os.fsync(output.fileno())
            os.replace(temporary, path)
        except BaseException:
            if Path(temporary).exists():
                shutil.move(temporary, archive / Path(temporary).name)
            raise
    for path in legacy:
        shutil.move(path, archive / path.name)
    print(f"Registered {APP_KEY}; autolaunch={auto_start}; desktop={desktop}")
    print(f"Registration backups: {archive}")
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_manifest", type=Path)
    parser.add_argument("registry", type=Path)
    parser.add_argument("data_directory", type=Path)
    parser.add_argument("backup_directory", type=Path)
    parser.add_argument("--no-autostart", action="store_true")
    parser.add_argument("--vr-overlay", action="store_true")
    parser.add_argument("--allow-missing-registry", action="store_true")
    args = parser.parse_args()
    try:
        register(args.source_manifest, args.registry, args.data_directory, args.backup_directory,
                 not args.no_autostart, not args.vr_overlay, args.allow_missing_registry)
    except (OSError, ValueError) as error:
        parser.exit(1, f"SteamVR registration failed: {error}\n")


if __name__ == "__main__":
    main()
