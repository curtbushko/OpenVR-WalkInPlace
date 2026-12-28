{
  description = "OpenVR-WalkInPlace package, development shell and Home Manager module";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    openvr = {
      url = "github:ValveSoftware/openvr/ae46a8dd0172580648c8922658a100439115d3eb";
      flake = false;
    };
    mlpack = {
      url = "github:mlpack/mlpack/4.6.2";
      flake = false;
    };
    ensmallen = {
      url = "github:mlpack/ensmallen/2.22.1";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      openvr,
      mlpack,
      ensmallen,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      runtime = import ./nix/runtime.nix { inherit pkgs; };
      package = pkgs.callPackage ./nix/package.nix {
        inherit
          runtime
          openvr
          mlpack
          ensmallen
          ;
      };
    in
    {
      packages.${system} = {
        default = package;
        openvr-walkinplace = package;
      };
      apps.${system} = {
        default = {
          type = "app";
          program = "${package}/bin/openvr-walkinplace";
        };
        desktop = {
          type = "app";
          program = "${package}/bin/openvr-walkinplace-desktop";
        };
      };
      homeManagerModules = {
        default = import ./nix/home-manager.nix { inherit self; };
        openvr-walkinplace = self.homeManagerModules.default;
      };
      devShells.${system}.default = pkgs.mkShell (
        runtime.environment
        // {
          nativeBuildInputs = [
            pkgs.cmake
            pkgs.ninja
            pkgs.pkg-config
            pkgs.git
            pkgs.shellcheck
            pkgs.shfmt
          ];
          buildInputs = runtime.libraries;
          MLPACK_INCLUDE_DIR = "${mlpack}/src";
          ENSMALLEN_INCLUDE_DIR = "${ensmallen}/include";
        }
      );
      checks.${system} = import ./nix/checks.nix {
        inherit
          self
          pkgs
          package
          home-manager
          ;
      };
      formatter.${system} = pkgs.nixfmt-rfc-style;
    };
}
