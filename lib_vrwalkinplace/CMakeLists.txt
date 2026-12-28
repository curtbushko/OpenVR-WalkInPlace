cmake_minimum_required(VERSION 3.18...3.31)

project(VRWalkInPlace)

# The version number.
set (VRWalkInPlace_VERSION_MAJOR 1)
set (VRWalkInPlace_VERSION_MINOR 0)
 
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "./lib")


include_directories ("../openvr/headers/")
## include_directories ("../third-party/boost_1_65_1/")

include_directories ("include")

add_library(VRWalkInPlace src/vrwalkinplace.cpp)

# Keep this subdirectory usable by the legacy build.sh as well.
find_package(Threads REQUIRED)
find_package(Boost REQUIRED)
set_target_properties(VRWalkInPlace PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_compile_features(VRWalkInPlace PUBLIC cxx_std_17)
target_include_directories(VRWalkInPlace PUBLIC
    "${CMAKE_CURRENT_SOURCE_DIR}/include"
    "${CMAKE_CURRENT_SOURCE_DIR}/../openvr/headers"
)
target_link_libraries(VRWalkInPlace PUBLIC Boost::boost Threads::Threads rt)
