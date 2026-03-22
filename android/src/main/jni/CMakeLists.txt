cmake_minimum_required(VERSION 3.13)
set(CMAKE_VERBOSE_MAKEFILE ON)
set(CMAKE_CXX_STANDARD 20)

project(react_codegen_RNAudioPcmStream)

include(${REACT_ANDROID_DIR}/cmake-utils/react-native-flags.cmake)

file(GLOB LIB_CUSTOM_SRCS CONFIGURE_DEPENDS cpp/*.cpp)

file(GLOB LIB_CODEGEN_SRCS CONFIGURE_DEPENDS
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/*.cpp
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/react/renderer/components/FugoodReactNativeAudioPcmStreamSpec/*.cpp
)

add_library(
  react_codegen_RNLiveAudioStream
  SHARED
  ${LIB_CUSTOM_SRCS}
  ${LIB_CODEGEN_SRCS}
)

target_include_directories(
  react_codegen_RNLiveAudioStream
  PUBLIC
  .
  ${CMAKE_CURRENT_SOURCE_DIR}/cpp
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni
)

target_link_libraries(
  react_codegen_RNLiveAudioStream
  ReactAndroid::reactnative
  ReactAndroid::jsi
  fbjni::fbjni
  log
)

target_compile_options(react_codegen_RNLiveAudioStream PRIVATE -DANDROID_STL=c++_shared)

target_include_directories(
  rnliveaudiostream_spec
  PRIVATE
  ${CMAKE_CURRENT_SOURCE_DIR}/cpp
)

target_link_libraries(
  rnliveaudiostream_spec
  fbjni::fbjni
  jsi
  reactnative
  log
)

target_compile_reactnative_options(rnliveaudiostream_spec PRIVATE)

target_include_directories(
  rnliveaudiostream_spec
  PRIVATE
  ${CMAKE_CURRENT_SOURCE_DIR}/cpp
)

target_link_libraries(
  rnliveaudiostream_spec
  ReactAndroid::reactnative
  ReactAndroid::jsi
  fbjni::fbjni
  log
)
