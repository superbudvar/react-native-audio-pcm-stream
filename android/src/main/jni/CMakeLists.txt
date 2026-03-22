cmake_minimum_required(VERSION 3.13)
set(CMAKE_VERBOSE_MAKEFILE ON)
set(CMAKE_CXX_STANDARD 20)

include("${REACT_NATIVE_DIR}/ReactAndroid/cmake-utils/folly-flags.cmake")
add_compile_options(${folly_FLAGS})

string(APPEND CMAKE_CXX_FLAGS " -fexceptions -frtti -fno-omit-frame-pointer -fstack-protector-all")
string(APPEND CMAKE_CXX_FLAGS " -fvisibility=hidden -ffunction-sections -fdata-sections")

project(rnliveaudiostream)

file(GLOB LIB_CUSTOM_SRCS CONFIGURE_DEPENDS cpp/*.cpp)
file(GLOB LIB_CODEGEN_SRCS CONFIGURE_DEPENDS
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/*.cpp
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/react/renderer/components/RNLiveAudioStreamSpec/*.cpp)

find_package(fbjni REQUIRED CONFIG)
find_package(ReactAndroid REQUIRED CONFIG)

add_library(
  rnliveaudiostream
  SHARED
  ${LIB_CUSTOM_SRCS}
  ${LIB_CODEGEN_SRCS}
)

target_include_directories(
  rnliveaudiostream
  PRIVATE
  ${CMAKE_CURRENT_SOURCE_DIR}
  ${CMAKE_CURRENT_SOURCE_DIR}/cpp
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni
  ${REACT_NATIVE_DIR}/ReactCommon
  ${REACT_NATIVE_DIR}/ReactCommon/yoga
  ${REACT_NATIVE_DIR}/ReactAndroid/src/main/jni
)

set_target_properties(rnliveaudiostream PROPERTIES LINKER_LANGUAGE CXX)

target_link_libraries(
  rnliveaudiostream
  log
  ReactAndroid::jsi
  fbjni::fbjni
  android
)

if(ReactAndroid_VERSION_MINOR GREATER_EQUAL 76)
  target_link_libraries(rnliveaudiostream ReactAndroid::reactnative)
else()
  target_link_libraries(rnliveaudiostream ReactAndroid::react_nativemodule_core)
endif()
