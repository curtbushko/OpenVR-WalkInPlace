{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.openvr-walkinplace;
  ini = pkgs.formats.ini { };
  configDirectory = "${config.xdg.configHome}/OpenVRWalkInPlace";
  dataDirectory = "${config.xdg.dataHome}/OpenVRWalkInPlace";
  stateDirectory = "${config.xdg.stateHome}/OpenVRWalkInPlace/nix-managed";
  helper = pkgs.writeShellApplication {
    name = "openvr-walkinplace-sync-file";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.diffutils
      pkgs.procps
    ];
    text = lib.removePrefix "#!/usr/bin/env bash\n" (builtins.readFile ./sync-managed-file.sh);
  };
  settingsSource =
    if cfg.settingsFile != null then
      builtins.path {
        path = cfg.settingsFile;
        name = "openvr-walkinplace-settings.ini";
      }
    else if cfg.settings != { } then
      ini.generate "OpenVRWalkInPlace.ini" cfg.settings
    else
      null;
  sync = source: target: state: ''
    run ${lib.getExe helper} ${
      lib.escapeShellArgs [
        (toString source)
        target
        state
        cfg.backupDirectory
        "OpenVR-WalkInPl"
      ]
    }
  '';
  isOutside = root: path: path != root && !(lib.hasPrefix "${root}/" path);
in
{
  options.programs.openvr-walkinplace = {
    enable = lib.mkEnableOption "OpenVR-WalkInPlace overlay and driver files";
    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.x86_64-linux.default;
      description = "OpenVR-WalkInPlace package to install.";
    };
    settings = lib.mkOption {
      type = ini.type;
      default = { };
      description = ''
        QSettings INI sections/keys. A writable copy is installed at
        $XDG_CONFIG_HOME/OpenVRWalkInPlace/OpenVRWalkInPlace.ini. App edits survive
        unchanged activations; changing the Nix declaration backs up and replaces
        the writable copy. Use settingsFile instead for an exported INI.
      '';
    };
    settingsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "INI snapshot to manage instead of structured settings. Do not use both options.";
    };
    models = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      example = lib.literalExpression ''{ "default.csv" = ./models/default.csv; }'';
      description = ''
        Recorded CSV model snapshots to restore to writable copies under
        $XDG_DATA_HOME/OpenVRWalkInPlace. Keys are CSV filenames, not paths.
        Unmanaged recordings are never removed. Model data placed in Nix is
        readable in the store; do not include secrets.
      '';
    };
    steamVR = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Register the packaged application with SteamVR without changing other applications. Close SteamVR before applying registration changes.";
      };
      autoStart = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Start WalkInPlace with SteamVR, waiting for a wireless headset to connect.";
      };
      desktop = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Open desktop controls on SteamVR startup; false opens the in-headset overlay.";
      };
    };
    backupDirectory = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/Backups/OpenVRWalkInPlace";
      description = "Absolute directory outside application lookup paths for replaced writable files.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.system == "x86_64-linux";
        message = "OpenVR-WalkInPlace currently supports x86_64-linux only.";
      }
      {
        assertion = cfg.settingsFile == null || cfg.settings == { };
        message = "Set only one of programs.openvr-walkinplace.settings and settingsFile.";
      }
      {
        assertion =
          lib.hasPrefix "/" cfg.backupDirectory
          && isOutside configDirectory cfg.backupDirectory
          && isOutside dataDirectory cfg.backupDirectory;
        message = "OpenVR-WalkInPlace backupDirectory must be absolute and outside its settings/data directories.";
      }
      {
        assertion = lib.all (name: name != ".csv" && baseNameOf name == name && lib.hasSuffix ".csv" name) (
          builtins.attrNames cfg.models
        );
        message = "OpenVR-WalkInPlace model keys must be plain .csv filenames, without directory components.";
      }
    ];
    home.packages = [ cfg.package ];
    xdg.enable = lib.mkDefault true;
    # A stable, generation-managed path for SteamVR registration; model files
    # remain writable beside this link. Driver registration stays explicit.
    xdg.dataFile."OpenVRWalkInPlace/driver".source = "${cfg.package}/lib/openvr/00vrwalkinplace";
    home.activation.openvrWalkInPlaceRegistration = lib.hm.dag.entryAfter [ "openvrWalkInPlaceFiles" ] (
      lib.optionalString cfg.steamVR.enable ''
        run ${pkgs.python3}/bin/python3 ${./register-steamvr.py} ${
          lib.escapeShellArgs [
            "${cfg.package}/libexec/openvr-walkinplace/manifest.vrmanifest"
            "${config.xdg.configHome}/openvr/openvrpaths.vrpath"
            dataDirectory
            cfg.backupDirectory
          ]
        } --allow-missing-registry ${lib.optionalString (!cfg.steamVR.autoStart) "--no-autostart"} ${
          lib.optionalString (!cfg.steamVR.desktop) "--vr-overlay"
        }
      ''
    );
    home.activation.openvrWalkInPlaceFiles = lib.hm.dag.entryAfter [ "linkGeneration" ] (
      lib.optionalString (settingsSource != null) (
        sync settingsSource "${configDirectory}/OpenVRWalkInPlace.ini" "${stateDirectory}/settings.ini"
      )
      + lib.concatStrings (
        lib.mapAttrsToList (
          name: source:
          sync (builtins.path {
            path = source;
            name = "openvr-walkinplace-model.csv";
          }) "${dataDirectory}/${name}" "${stateDirectory}/models/${name}"
        ) cfg.models
      )
    );
  };
}
