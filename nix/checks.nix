{
  self,
  pkgs,
  package,
  home-manager,
}:
let
  inherit (pkgs) lib;
  fixture =
    homeDirectory: gameType: model:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        self.homeManagerModules.default
        {
          home.username = "wip-module-test";
          home.homeDirectory = homeDirectory;
          home.stateVersion = "25.11";
          programs.openvr-walkinplace = {
            enable = true;
            settings.walkInPlaceSettings = {
              "walkInPlaceProfiles\\size" = 1;
              "walkInPlaceProfiles\\1\\profileName" = "default";
              "walkInPlaceProfiles\\1\\gameType" = gameType;
              "walkInPlaceProfiles\\1\\wipEnabled" = false;
              "walkInPlaceProfiles\\1\\trkr2Serial" = "human://LEFT_FOOT";
            };
            models."fixture.csv" = model;
          };
        }
      ];
    };
  initial = fixture "/home/wip module test" 4 ../tests/fixtures/nix-model.csv;
  changed = fixture "/home/wip module test" 1 ../tests/fixtures/nix-model-updated.csv;
  activation =
    configuration:
    pkgs.writeShellScript "wip-module-fixture" ''
      set -euo pipefail
      run() {
        if [[ -v DRY_RUN ]]; then printf 'Dry run: %s\n' "$*"; else "$@"; fi
      }
      ${configuration.config.home.activation.openvrWalkInPlaceFiles.data}
    '';
in
{
  package = package;
  # Upstream HM's profile activation has unquoted home paths; exercise our own
  # activation with spaces separately, without patching the upstream module.
  home-manager =
    (fixture "/home/wip-module-test" 4 ../tests/fixtures/nix-model.csv).activationPackage;
  managed-files =
    pkgs.runCommand "openvr-walkinplace-managed-files-test"
      {
        nativeBuildInputs = [
          pkgs.bash
          pkgs.coreutils
          pkgs.diffutils
          pkgs.procps
          pkgs.shellcheck
          pkgs.shfmt
        ];
      }
      ''
        shellcheck ${./sync-managed-file.sh} ${../tests/nix-managed-files.sh}
        shfmt -d ${./sync-managed-file.sh} ${../tests/nix-managed-files.sh}
        bash ${../tests/nix-managed-files.sh} ${./sync-managed-file.sh}
        touch "$out"
      '';
  autostart =
    pkgs.runCommand "openvr-walkinplace-autostart-test"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.bash
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.procps
          pkgs.shellcheck
          pkgs.shfmt
        ];
      }
      ''
        shellcheck ${../linux/autostart.sh} ${../tests/nix-autostart.sh}
        shfmt -d ${../linux/autostart.sh} ${../tests/nix-autostart.sh}
        bash ${../tests/nix-autostart.sh} ${../linux/autostart.sh}
        python3 ${../tests/steamvr-registration.py} ${./register-steamvr.py}
        touch "$out"
      '';
  home-manager-files =
    pkgs.runCommand "openvr-walkinplace-home-manager-files-test"
      {
        nativeBuildInputs = [
          pkgs.pkg-config
          pkgs.stdenv.cc
          pkgs.bash
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.findutils
        ];
        buildInputs = [ pkgs.qt5.qtbase ];
        dontWrapQtApps = true;
      }
      ''
        export HOME="$TMPDIR/home with spaces"
        mkdir -p "$HOME"
        substitute ${activation initial} initial.sh --replace-fail '/home/wip module test' "$HOME"
        substitute ${activation changed} changed.sh --replace-fail '/home/wip module test' "$HOME"
        DRY_RUN=1 bash initial.sh
        test ! -e "$HOME/.config/OpenVRWalkInPlace"
        bash initial.sh
        config="$HOME/.config/OpenVRWalkInPlace/OpenVRWalkInPlace.ini"
        model="$HOME/.local/share/OpenVRWalkInPlace/fixture.csv"
        test -w "$config"
        test -w "$model"
        cmp ${../tests/fixtures/nix-model.csv} "$model"
        read -r -a cflags <<< "$(pkg-config --cflags Qt5Core)"
        read -r -a libs <<< "$(pkg-config --libs Qt5Core)"
        c++ -fPIC "''${cflags[@]}" ${../tests/nix-settings.cpp} -o settings-check "''${libs[@]}"
        ./settings-check "$config" 4
        printf '\n[AppEdited]\nkeep=yes\n' >> "$config"
        printf 'user recording\n' > "$HOME/.local/share/OpenVRWalkInPlace/user-recording.csv"
        bash initial.sh
        grep -q 'keep=yes' "$config"
        bash changed.sh
        ./settings-check "$config" 1
        cmp ${../tests/fixtures/nix-model-updated.csv} "$model"
        grep -q 'user recording' "$HOME/.local/share/OpenVRWalkInPlace/user-recording.csv"
        grep -r -q 'keep=yes' "$HOME/Backups/OpenVRWalkInPlace"
        test "$(find "$HOME/Backups/OpenVRWalkInPlace" -type f | wc -l)" -eq 2
        touch "$out"
      '';
}
