if(NOT TARGET fbjni::fbjni)
add_library(fbjni::fbjni SHARED IMPORTED)
set_target_properties(fbjni::fbjni PROPERTIES
    IMPORTED_LOCATION "/home/budvar/.gradle/caches/8.14.3/transforms/5c0a9bd61bc414562369c470f16ff6c8/transformed/fbjni-0.3.0/prefab/modules/fbjni/libs/android.arm64-v8a/libfbjni.so"
    INTERFACE_INCLUDE_DIRECTORIES "/home/budvar/.gradle/caches/8.14.3/transforms/5c0a9bd61bc414562369c470f16ff6c8/transformed/fbjni-0.3.0/prefab/modules/fbjni/include"
    INTERFACE_LINK_LIBRARIES ""
)
endif()

