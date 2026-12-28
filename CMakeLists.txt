cmake_minimum_required(VERSION 3.18...3.31)

project(OpenVRWalkInPlace VERSION 4.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

if(NOT CMAKE_SYSTEM_NAME STREQUAL "Linux"
   OR NOT CMAKE_SIZEOF_VOID_P EQUAL 8
   OR NOT CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|amd64|AMD64)$")
    message(FATAL_ERROR "The CMake build supports x86_64 Linux. Use the Visual Studio solution on Windows.")
endif()

if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/openvr/headers/openvr.h")
    message(FATAL_ERROR "OpenVR is missing. Run: git submodule update --init --recursive")
endif()

find_package(Threads REQUIRED)
find_package(Boost REQUIRED COMPONENTS filesystem system)

add_library(OpenVR SHARED IMPORTED)
set_target_properties(OpenVR PROPERTIES
    IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/openvr/lib/linux64/libopenvr_api.so"
    IMPORTED_NO_SONAME TRUE
    INTERFACE_INCLUDE_DIRECTORIES "${CMAKE_CURRENT_SOURCE_DIR}/openvr/headers"
)

include(CTest)

add_subdirectory(lib_vrwalkinplace)
add_subdirectory(client_overlay)
add_subdirectory(driver_vrwalkinplace)
