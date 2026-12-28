# Nix package and Home Manager

Supported platform: **x86_64-linux**. The flake pins nixpkgs, the same OpenVR SDK
revision as the repository submodule, mlpack and ensmallen. Building a package
requires neither a manually initialized submodule nor SteamVR/VR hardware.
Running it requires SteamVR, a connected headset, working XWayland and host GPU
drivers. It does not bundle SteamVR or GPU drivers.

## Build and run

```sh
nix build path:.
./result/bin/openvr-walkinplace-desktop  # normal desktop controls
./result/bin/openvr-walkinplace          # in-headset dashboard overlay
```

Or use `nix run path:.#desktop` / `nix run path:.`. Only start one instance.
`path:.` includes new files in an uncommitted checkout; after committing, `.`
works too. The package has its own Qt/QML, fontconfig, OpenVR and Vulkan runtime
paths. It does not run `nix develop` or depend on this checkout at runtime.

The package contains:

- `bin/openvr-walkinplace`, `bin/openvr-walkinplace-desktop` and the SteamVR-only
  `bin/openvr-walkinplace-autostart` headset-waiting launcher
- `lib/openvr/00vrwalkinplace/` — SteamVR driver and resources
- `libexec/openvr-walkinplace/` — executable, OpenVR API, QML and app manifest
- `share/openvr-walkinplace/bindings/` — optional Alyx movement binding
- A desktop application launcher

## Add the input to your Nix configuration

While working locally:

```nix
inputs.openvr-walkinplace.url = "path:/absolute/path/to/OpenVR-WalkInPlace";
```

Once these changes have been committed and pushed, you can use the corresponding
GitHub flake URL/revision instead. Do not point a remote input at unpushed changes.

The package can also be used without Home Manager:

```nix
# NixOS module, with `inputs` supplied through specialArgs:
{ inputs, pkgs, ... }: {
  environment.systemPackages = [
    inputs.openvr-walkinplace.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
```

This installs the binary, not user settings or SteamVR registration.

## Preserve user settings and recordings with Home Manager

Copy the files you want to keep into **your own Nix configuration repository**:

- `~/.config/OpenVRWalkInPlace/OpenVRWalkInPlace.ini`
- `~/.local/share/OpenVRWalkInPlace/default.csv` (optional personal recording)

Then import the module in your Home Manager configuration:

```nix
{ inputs, ... }: {
  imports = [ inputs.openvr-walkinplace.homeManagerModules.default ];
  programs.openvr-walkinplace = {
    enable = true;
    settingsFile = ./OpenVRWalkInPlace.ini;
    models."default.csv" = ./models/default.csv; # Optional; use your own recording.
  };
}
```

Supply `inputs` through `extraSpecialArgs` for standalone Home Manager, or
`home-manager.extraSpecialArgs = { inherit inputs; };` when using the NixOS
Home Manager module. Build/switch your existing configuration normally; this
repository does not activate or rewrite your host configuration automatically.

Alternatively, define INI sections/keys with `settings` instead of `settingsFile`:

```nix
programs.openvr-walkinplace = {
  enable = true;
  settings.walkInPlaceSettings = {
    "walkInPlaceProfiles\\size" = 1;
    "walkInPlaceProfiles\\1\\profileName" = "default";
    "walkInPlaceProfiles\\1\\modelFile" = "default";
    "walkInPlaceProfiles\\1\\gameType" = 4; # Thumbstick.
    "walkInPlaceProfiles\\1\\wipEnabled" = true;
  };
};
```

Use **one** of `settings` and `settingsFile`, not both. For the complete named
SlimeVR-foot setup, see [`nix/examples/slimevr-feet.nix`](../nix/examples/slimevr-feet.nix).
It restores feet by serial even if SteamVR's device order changes. It does not
include a fabricated movement model.

### Writable-file lifecycle

The module deliberately does **not** symlink the live INI or CSVs into the
read-only store. WalkInPlace needs to save profiles and record models.

- First activation installs writable copies at the requested XDG paths.
- Reapplying the same declared contents preserves app edits and recordings.
- Changing a declared file backs up its current writable copy, then replaces it.
- If a managed live file is missing, activation recreates it from its declaration.
- Unmanaged recordings and files removed from `models` are not deleted.
- Close WalkInPlace before applying changed declarations; activation refuses to
  replace its files while the app is running. Also close SteamVR before the first
  application registration or package/launch-mode changes. Existing symlink destinations are
  refused rather than silently replacing another manager's file.
- Backups go to `~/Backups/OpenVRWalkInPlace/`, outside application lookup paths.
  Override with `backupDirectory` if needed. Last-declared copies are metadata in
  `$XDG_STATE_HOME/OpenVRWalkInPlace/nix-managed/`; the app never reads them.
- To retain new in-app changes declaratively, copy the updated writable INI/CSV
  back into your consumer flake before rebuilding.

Nix-store files are locally readable. Do not include secrets or private recordings
unless you intend to make them accessible there. This repository never copies
your personal settings/models into its source or package automatically.

WIP now starts enabled by default. An explicit saved `wipEnabled=false` is still
respected. Turn WIP off before recording a new model or changing movement bindings.

## Register the packaged driver with SteamVR

Home Manager registers the application for **automatic startup with SteamVR** by
default, using a canonical lowercase app key and absolute launch path. It opens
the desktop controls after the headset connects, not an error dialog while a
wireless headset is still offline. The waiter exits if SteamVR stops.
Startup diagnostics are appended to
`$XDG_STATE_HOME/OpenVRWalkInPlace/autostart.log` (normally
`~/.local/state/OpenVRWalkInPlace/autostart.log`).

Set `programs.openvr-walkinplace.steamVR.desktop = false;` for the in-headset
overlay instead, `steamVR.autoStart = false;` to register without autostart, or
`steamVR.enable = false;` to leave application registration entirely manual.

Registration preserves other applications and archives old WalkInPlace
registrations outside SteamVR lookup paths. Changed registrations require
SteamVR to be closed; unchanged reapplication does not. If SteamVR has never
been run, initialize it once, close it, and reapply Home Manager.

The module also creates a stable **driver** link at
`~/.local/share/OpenVRWalkInPlace/driver` (or the corresponding XDG data path).
Driver registration remains explicit. Activation does not restart SteamVR.

After applying your configuration, **close SteamVR and WalkInPlace**, then register
that stable path. For an existing installation, replace only this driver's old
registration, preserving other drivers:

```sh
registry="${XDG_CONFIG_HOME:-$HOME/.config}/openvr/openvrpaths.vrpath"
runtime="$(jq -er '.runtime[0]' "$registry")"
backup="$HOME/Backups/OpenVRWalkInPlace"
mkdir -p "$backup"
cp -p "$registry" "$backup/openvrpaths-before-nix-$(date -u +%Y%m%dT%H%M%SZ).vrpath"
"$runtime/bin/vrpathreg.sh" removedriverswithname 00vrwalkinplace
"$runtime/bin/vrpathreg.sh" adddriver "${XDG_DATA_HOME:-$HOME/.local/share}/OpenVRWalkInPlace/driver"
"$runtime/bin/vrpathreg.sh" finddriver 00vrwalkinplace
```

Restart SteamVR and connect the headset. With Home Manager's default application
registration, WalkInPlace starts automatically. For a package-only installation
without the module, `openvr-walkinplace -installmanifest` registers the package's
application manifest with the running runtime; use `openvr-walkinplace-desktop`
for a manual desktop launch.

Without Home Manager, register the package's `lib/openvr/00vrwalkinplace` path
instead, and update registration when the package path changes. With the stable
Home Manager link, restart SteamVR after package upgrades so it loads the new
library. Changing the flake alone does not replace an already-registered local
build or an already-running process.

The optional Alyx binding is shipped as a file but is not silently installed into
Steam-managed game files. See [`linux/bindings/README.md`](../linux/bindings/README.md).

## Verification

```sh
nix flake check path:.
```

Checks build the package and run CTest, verify installed library resolution and
manifest paths, build a real Home Manager generation, and exercise mutable file
activation in an isolated home directory (including dry runs, backups and app-edit
preservation), canonical registration, and headset-readiness retries. None of
these checks starts SteamVR, enables live locomotion or
activates your real Home Manager configuration.
