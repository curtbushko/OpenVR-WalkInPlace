find_package(Qt5 5.9 REQUIRED COMPONENTS Core Gui Widgets Quick Multimedia)
find_package(OpenGL REQUIRED)
find_package(Armadillo REQUIRED)
find_path(MLPACK_INCLUDE_DIR mlpack/core.hpp HINTS ENV MLPACK_INCLUDE_DIR REQUIRED)
find_path(ENSMALLEN_INCLUDE_DIR ensmallen.hpp HINTS ENV ENSMALLEN_INCLUDE_DIR REQUIRED)
find_path(CEREAL_INCLUDE_DIR cereal/cereal.hpp REQUIRED)

add_library(overlay-core STATIC
    src/overlaycontroller.cpp
    src/overlaycontroller.h
    src/storagepaths.h
    src/tabcontrollers/WalkInPlaceTabController.cpp
    src/tabcontrollers/WalkInPlaceTabController.h
)
set_target_properties(overlay-core PROPERTIES AUTOMOC ON)
target_include_directories(overlay-core PUBLIC
    "${CMAKE_CURRENT_SOURCE_DIR}/src"
    ${MLPACK_INCLUDE_DIR}
    ${ENSMALLEN_INCLUDE_DIR}
    ${CEREAL_INCLUDE_DIR}
    ${ARMADILLO_INCLUDE_DIRS}
)
# mlpack 4 is header-only; there is no libmlpack to link.
target_link_libraries(overlay-core PUBLIC
    VRWalkInPlace OpenVR Boost::filesystem Boost::system
    Qt5::Core Qt5::Gui Qt5::Widgets Qt5::Quick Qt5::Multimedia
    OpenGL::GL ${ARMADILLO_LIBRARIES}
)

add_executable(OpenVR-WalkInPlaceOverlay src/main.cpp)
target_link_libraries(OpenVR-WalkInPlaceOverlay PRIVATE overlay-core)
add_executable(openvr-walkinplace-runtime-ready src/runtime-ready.cpp)
target_link_libraries(openvr-walkinplace-runtime-ready PRIVATE OpenVR)

if(BUILD_TESTING)
    find_package(Qt5 REQUIRED COMPONENTS Test)
    add_executable(tracker-selection-test ../tests/tracker-selection.cpp)
    set_target_properties(tracker-selection-test PROPERTIES AUTOMOC ON)
    target_link_libraries(tracker-selection-test PRIVATE overlay-core Qt5::Test)
    target_compile_definitions(tracker-selection-test PRIVATE
        QML_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/bin/x64/res/qml"
    )
    add_executable(storage-paths-test ../tests/storage-paths.cpp)
    set_target_properties(storage-paths-test PROPERTIES AUTOMOC ON)
    target_include_directories(storage-paths-test PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(storage-paths-test PRIVATE Qt5::Core Qt5::Test)
    add_test(NAME storage-paths COMMAND storage-paths-test)
    add_test(NAME tracker-selection COMMAND tracker-selection-test)
    set_tests_properties(tracker-selection PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software;QT_STYLE_OVERRIDE=Fusion;QT_QPA_PLATFORMTHEME="
    )
endif()

# Keep development resources next to the executable, without the old qt.conf
# (which redirects Qt's Nix-provided plugin paths to an Ubuntu-style bundle).
add_custom_target(overlay-resources ALL
    COMMAND ${CMAKE_COMMAND} -E copy_directory
        "${CMAKE_CURRENT_SOURCE_DIR}/bin/x64/res"
        "${CMAKE_CURRENT_BINARY_DIR}/res"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
        "${CMAKE_CURRENT_SOURCE_DIR}/bin/x64/manifest.vrmanifest"
        "${CMAKE_CURRENT_BINARY_DIR}/manifest.vrmanifest"
    VERBATIM
)
add_dependencies(OpenVR-WalkInPlaceOverlay overlay-resources)
