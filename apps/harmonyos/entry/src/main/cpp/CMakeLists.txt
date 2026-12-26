cmake_minimum_required(VERSION 3.5.0)
project(hmtrans_cast)

set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})

add_library(hmtrans_cast SHARED
    screen_capture_module.cpp
)

target_include_directories(hmtrans_cast PRIVATE ${NATIVERENDER_ROOT_PATH})

target_link_libraries(hmtrans_cast PUBLIC
    libace_napi.z.so
    libhilog_ndk.z.so
    libnative_avscreen_capture.so
    libnative_media_codecbase.so
    libnative_media_core.so
    libnative_media_venc.so
    libnative_window.so
)

# Pairing cryptography is an independent, tiny Rust static library shared with Swift.
# It is built from the checked-in Cargo.lock, never from an unversioned prebuilt binary.
if(DEFINED ENV{HMTRANS_PAIRING_CORE_DIR})
    set(PAIRING_ROOT "$ENV{HMTRANS_PAIRING_CORE_DIR}")
else()
    get_filename_component(PAIRING_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../../../../.." ABSOLUTE)
    set(PAIRING_ROOT "${PAIRING_ROOT}/pairing-core")
endif()
find_program(HMTRANS_CARGO cargo HINTS "$ENV{HOME}/.cargo/bin")
if(NOT HMTRANS_CARGO)
    message(FATAL_ERROR "HMTrans pairing requires cargo and the HarmonyOS Rust target")
endif()
if(OHOS_ARCH STREQUAL "arm64-v8a")
    set(PAIRING_TARGET "aarch64-unknown-linux-ohos")
elseif(OHOS_ARCH STREQUAL "x86_64")
    set(PAIRING_TARGET "x86_64-unknown-linux-ohos")
else()
    message(FATAL_ERROR "Unsupported HMTrans pairing architecture: ${OHOS_ARCH}")
endif()
set(PAIRING_TARGET_DIR "${CMAKE_CURRENT_BINARY_DIR}/pairing-rust")
set(PAIRING_LIB "${PAIRING_TARGET_DIR}/${PAIRING_TARGET}/release/libhmtrans_pairing.a")
add_custom_command(OUTPUT "${PAIRING_LIB}"
    COMMAND "${HMTRANS_CARGO}" build --release --locked --manifest-path "${PAIRING_ROOT}/Cargo.toml"
        --target "${PAIRING_TARGET}" --target-dir "${PAIRING_TARGET_DIR}"
    DEPENDS "${PAIRING_ROOT}/Cargo.toml" "${PAIRING_ROOT}/Cargo.lock" "${PAIRING_ROOT}/src/lib.rs"
    VERBATIM)
add_custom_target(hmtrans_pairing_core DEPENDS "${PAIRING_LIB}")
add_library(hmtrans_pairing SHARED pairing_module.cpp)
add_dependencies(hmtrans_pairing hmtrans_pairing_core)
target_include_directories(hmtrans_pairing PRIVATE "${PAIRING_ROOT}/include")
target_link_libraries(hmtrans_pairing PRIVATE "${PAIRING_LIB}" libace_napi.z.so)
target_link_options(hmtrans_pairing PRIVATE "-Wl,--exclude-libs,ALL")
