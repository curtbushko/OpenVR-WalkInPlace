{
  lib,
  stdenv,
  cmake,
  ninja,
  pkg-config,
  makeWrapper,
  patchelf,
  jq,
  coreutils,
  procps,
  qt5,
  mlpack,
  ensmallen,
  openvr,
  runtime,
}:

stdenv.mkDerivation (
  runtime.environment
  // {
    pname = "openvr-walkinplace";
    version = "4.3";

    # Include source/assets explicitly: no build tree, local installs or user models.
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [
        ../CMakeLists.txt
        ../LICENSE
        ../client_overlay/CMakeLists.txt
        ../client_overlay/src
        ../client_overlay/bin/x64/res
        ../client_overlay/bin/x64/manifest.vrmanifest
        ../driver_vrwalkinplace/CMakeLists.txt
        ../driver_vrwalkinplace/src
        ../driver_vrwalkinplace/resources
        ../driver_vrwalkinplace/driver.vrdrivermanifest
        ../lib_vrwalkinplace/CMakeLists.txt
        ../lib_vrwalkinplace/src
        ../lib_vrwalkinplace/include
        ../tests/tracker-selection.cpp
        ../tests/storage-paths.cpp
        ../linux/bindings
        ../linux/autostart.sh
      ];
    };

    nativeBuildInputs = [
      cmake
      ninja
      pkg-config
      makeWrapper
      patchelf
      jq
      qt5.wrapQtAppsHook
    ];
    buildInputs = runtime.libraries;
    dontWrapQtApps = true;
    MLPACK_INCLUDE_DIR = "${mlpack}/src";
    ENSMALLEN_INCLUDE_DIR = "${ensmallen}/include";

    # Pin the exact SDK gitlink separately, so consumers need no mutable submodule.
    postPatch = ''
      ln -s ${openvr} openvr
    '';
    cmakeFlags = [
      "-DCMAKE_BUILD_TYPE=Release"
      "-DBUILD_TESTING=ON"
    ];
    doCheck = true;
    preCheck = ''
      export HOME="$TMPDIR/test-home"
      mkdir -p "$HOME"
    '';
    checkPhase = ''
      runHook preCheck
      ctest --output-on-failure
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall
      appDir="$out/libexec/openvr-walkinplace"
      driverDir="$out/lib/openvr/00vrwalkinplace"
      mkdir -p "$appDir" "$driverDir/bin/linux64" "$out/bin" "$out/share/applications"
      install -m755 client_overlay/OpenVR-WalkInPlaceOverlay "$appDir/OpenVR-WalkInPlaceOverlay"
      install -m755 client_overlay/openvr-walkinplace-runtime-ready "$appDir/openvr-walkinplace-runtime-ready"
      install -m755 ../linux/autostart.sh "$appDir/autostart.sh"
      install -m755 ${openvr}/lib/linux64/libopenvr_api.so "$appDir/libopenvr_api.so"
      cp -r ../client_overlay/bin/x64/res "$appDir/res"
      jq --arg executable "$out/bin/openvr-walkinplace-autostart" \
        '.applications[0].binary_path_linux = $executable | .applications[0].binary_path = $executable' \
        ../client_overlay/bin/x64/manifest.vrmanifest > "$appDir/manifest.vrmanifest"
      install -m755 driver_vrwalkinplace/lib/libDriverWalkInPlace.so "$driverDir/bin/linux64/driver_00vrwalkinplace.so"
      install -m644 ../driver_vrwalkinplace/driver.vrdrivermanifest "$driverDir/driver.vrdrivermanifest"
      cp -r ../driver_vrwalkinplace/resources "$driverDir/resources"
      mkdir -p "$out/share/openvr-walkinplace"
      cp -r ../linux/bindings "$out/share/openvr-walkinplace/bindings"

      makeWrapper "$appDir/OpenVR-WalkInPlaceOverlay" "$out/bin/openvr-walkinplace" \
        --chdir "$appDir" \
        --set LD_LIBRARY_PATH ${lib.escapeShellArg runtime.environment.LD_LIBRARY_PATH} \
        --set FONTCONFIG_FILE ${lib.escapeShellArg runtime.environment.FONTCONFIG_FILE} \
        --set FONTCONFIG_PATH ${lib.escapeShellArg runtime.environment.FONTCONFIG_PATH} \
        --set QT_PLUGIN_PATH ${lib.escapeShellArg runtime.environment.QT_PLUGIN_PATH} \
        --set QML2_IMPORT_PATH ${lib.escapeShellArg runtime.environment.QML2_IMPORT_PATH} \
        --set QT_QPA_PLATFORM xcb --set QT_STYLE_OVERRIDE Fusion \
        --set STEAMVR_APPKEY pottedmeat7.vrwalkinplace \
        --unset LD_PRELOAD --unset QT_QPA_PLATFORMTHEME --unset QT_QPA_PLATFORM_PLUGIN_PATH
      makeWrapper "$out/bin/openvr-walkinplace" "$out/bin/openvr-walkinplace-desktop" --add-flags -desktop
      makeWrapper "$appDir/autostart.sh" "$out/bin/openvr-walkinplace-autostart" \
        --add-flags "$appDir/openvr-walkinplace-runtime-ready $out/bin/openvr-walkinplace" \
        --prefix PATH : ${
          lib.makeBinPath [
            coreutils
            procps
          ]
        } \
        --set LD_LIBRARY_PATH ${lib.escapeShellArg runtime.environment.LD_LIBRARY_PATH} --unset LD_PRELOAD
      printf '%s\n' '[Desktop Entry]' 'Type=Application' 'Name=OpenVR WalkInPlace' \
        "Exec=$out/bin/openvr-walkinplace-desktop" "Icon=$appDir/res/thumbicon.png" \
        'Categories=Game;' > "$out/share/applications/openvr-walkinplace.desktop"
      runHook postInstall
    '';

    preFixup = ''
      appDir="$out/libexec/openvr-walkinplace"
      patchelf --set-rpath "$appDir:${
        lib.makeLibraryPath (
          runtime.libraries
          ++ [
            stdenv.cc.cc.lib
            stdenv.cc.libc
          ]
        )
      }" "$appDir/OpenVR-WalkInPlaceOverlay"
      patchelf --set-rpath "$appDir:${
        lib.makeLibraryPath [
          stdenv.cc.cc.lib
          stdenv.cc.libc
        ]
      }" "$appDir/openvr-walkinplace-runtime-ready"
      patchelf --set-rpath ${
        lib.escapeShellArg (
          lib.makeLibraryPath [
            stdenv.cc.cc.lib
            stdenv.cc.libc
          ]
        )
      } "$appDir/libopenvr_api.so"
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      test -x "$out/bin/openvr-walkinplace"
      test -x "$out/bin/openvr-walkinplace-desktop"
      test -x "$out/bin/openvr-walkinplace-autostart"
      test -f "$out/libexec/openvr-walkinplace/res/qml/mainwidget.qml"
      test -f "$out/lib/openvr/00vrwalkinplace/driver.vrdrivermanifest"
      test -f "$out/lib/openvr/00vrwalkinplace/bin/linux64/driver_00vrwalkinplace.so"
      patchelf --print-needed "$out/libexec/openvr-walkinplace/OpenVR-WalkInPlaceOverlay" > needed.txt
      grep -Fx libopenvr_api.so needed.txt
      if grep -E '/build/|/home/' needed.txt; then
        echo 'Installed binary refers to a checkout/build path' >&2
        exit 1
      fi
      ldd "$out/libexec/openvr-walkinplace/OpenVR-WalkInPlaceOverlay" > linkage.txt
      if grep 'not found' linkage.txt; then exit 1; fi
      jq -e --arg executable "$out/bin/openvr-walkinplace-autostart" \
        '.applications[0].binary_path_linux == $executable' "$out/libexec/openvr-walkinplace/manifest.vrmanifest"
    '';

    meta = {
      description = "SteamVR walk-in-place overlay and virtual locomotion driver";
      homepage = "https://github.com/curtbushko/OpenVR-WalkInPlace";
      license = lib.licenses.gpl3Only;
      platforms = [ "x86_64-linux" ];
      mainProgram = "openvr-walkinplace";
    };
  }
)
