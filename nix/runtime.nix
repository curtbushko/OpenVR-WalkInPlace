{ pkgs }:
let
  qtPackages = [
    pkgs.qt5.qtbase
    pkgs.qt5.qtdeclarative
    pkgs.qt5.qtmultimedia
    pkgs.qt5.qtquickcontrols
    pkgs.qt5.qtquickcontrols2
    pkgs.qt5.qtgraphicaleffects
    pkgs.qt5.qtsvg
  ];
  fontConfig = pkgs.makeFontsConf {
    fontDirectories = [ pkgs.dejavu_fonts ];
    includes = [ "${pkgs.fontconfig.out}/etc/fonts/conf.d" ];
  };
in
{
  inherit qtPackages;
  libraries = [
    pkgs.boost
    pkgs.armadillo
    pkgs.cereal
    pkgs.libGL
    pkgs.libuuid
    pkgs.fontconfig
    pkgs.vulkan-loader
  ]
  ++ qtPackages;

  environment = {
    # SteamVR dlopens these libraries for vrclient and GL/Vulkan texture sharing.
    LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath [
      pkgs.libGL
      pkgs.libuuid
      pkgs.vulkan-loader
    ];
    FONTCONFIG_FILE = toString fontConfig;
    FONTCONFIG_PATH = "${pkgs.fontconfig.out}/etc/fonts";
    QT_PLUGIN_PATH = pkgs.lib.makeSearchPath pkgs.qt5.qtbase.qtPluginPrefix (
      map pkgs.lib.getBin qtPackages
    );
    QML2_IMPORT_PATH = pkgs.lib.makeSearchPath pkgs.qt5.qtbase.qtQmlPrefix (
      map pkgs.lib.getBin qtPackages
    );
  };
}
