# Unit tests for Windows Firebase C++ SDK download and extract helpers.
# Run with:
#   cmake -P packages/firebase_core/firebase_core/windows/cmake/firebase_cpp_sdk_test.cmake

cmake_minimum_required(VERSION 3.14)

get_filename_component(FIREBASE_CPP_SDK_TEST_DIR "${CMAKE_CURRENT_LIST_FILE}" DIRECTORY)
include("${FIREBASE_CPP_SDK_TEST_DIR}/firebase_cpp_sdk.cmake")

set(FIREBASE_CPP_SDK_TEST_FAILURES 0)
set(FIREBASE_CPP_SDK_TEST_COUNT 0)

function(firebase_cpp_sdk_test_fail message)
  math(EXPR FIREBASE_CPP_SDK_TEST_FAILURES "${FIREBASE_CPP_SDK_TEST_FAILURES} + 1")
  set(FIREBASE_CPP_SDK_TEST_FAILURES "${FIREBASE_CPP_SDK_TEST_FAILURES}" PARENT_SCOPE)
  message(SEND_ERROR "FAIL: ${message}")
endfunction()

function(firebase_cpp_sdk_test_pass name)
  math(EXPR FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT} + 1")
  set(FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT}" PARENT_SCOPE)
  message(STATUS "PASS: ${name}")
endfunction()

function(firebase_cpp_sdk_assert_equal actual expected name)
  if(NOT "${actual}" STREQUAL "${expected}")
    firebase_cpp_sdk_test_fail("${name}: expected '${expected}', got '${actual}'")
    set(FIREBASE_CPP_SDK_TEST_FAILURES "${FIREBASE_CPP_SDK_TEST_FAILURES}" PARENT_SCOPE)
  else()
    firebase_cpp_sdk_test_pass("${name}")
    set(FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT}" PARENT_SCOPE)
  endif()
endfunction()

function(firebase_cpp_sdk_assert_exists path name)
  if(NOT EXISTS "${path}")
    firebase_cpp_sdk_test_fail("${name}: missing ${path}")
    set(FIREBASE_CPP_SDK_TEST_FAILURES "${FIREBASE_CPP_SDK_TEST_FAILURES}" PARENT_SCOPE)
  else()
    firebase_cpp_sdk_test_pass("${name}")
    set(FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT}" PARENT_SCOPE)
  endif()
endfunction()

function(firebase_cpp_sdk_assert_missing path name)
  if(EXISTS "${path}")
    firebase_cpp_sdk_test_fail("${name}: unexpected ${path}")
    set(FIREBASE_CPP_SDK_TEST_FAILURES "${FIREBASE_CPP_SDK_TEST_FAILURES}" PARENT_SCOPE)
  else()
    firebase_cpp_sdk_test_pass("${name}")
    set(FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT}" PARENT_SCOPE)
  endif()
endfunction()

function(firebase_cpp_sdk_write_file path contents)
  get_filename_component(_dir "${path}" DIRECTORY)
  file(MAKE_DIRECTORY "${_dir}")
  file(WRITE "${path}" "${contents}")
endfunction()

function(firebase_cpp_sdk_create_mock_sdk sdk_root)
  firebase_cpp_sdk_write_file("${sdk_root}/CMakeLists.txt" "mock sdk")
  firebase_cpp_sdk_write_file("${sdk_root}/include/firebase/version.h" "mock header")
  firebase_cpp_sdk_write_file("${sdk_root}/readme.md" "mock readme")
  foreach(_runtime MD MT)
    foreach(_arch x86 x64)
      foreach(_config Debug Release)
        firebase_cpp_sdk_write_file(
          "${sdk_root}/libs/windows/VS2019/${_runtime}/${_arch}/${_config}/firebase_app.lib"
          "${_runtime}-${_arch}-${_config}")
      endforeach()
    endforeach()
  endforeach()
endfunction()

function(firebase_cpp_sdk_create_mock_zip work_dir zip_path)
  set(_sdk_parent "${work_dir}/sdk_src")
  file(REMOVE_RECURSE "${_sdk_parent}")
  firebase_cpp_sdk_create_mock_sdk("${_sdk_parent}/firebase_cpp_sdk_windows")
  execute_process(
    COMMAND ${CMAKE_COMMAND} -E chdir "${_sdk_parent}"
            ${CMAKE_COMMAND} -E tar cf "${zip_path}" --format=zip firebase_cpp_sdk_windows
    RESULT_VARIABLE _zip_result)
  if(NOT _zip_result EQUAL 0)
    message(FATAL_ERROR "Failed to create mock Firebase C++ SDK zip")
  endif()
endfunction()

function(firebase_cpp_sdk_reset_options)
  set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "OFF" PARENT_SCOPE)
  set(FIREBASE_CPP_SDK_EXTRACT_ARCH "" PARENT_SCOPE)
  set(FIREBASE_CPP_SDK_EXTRACT_RUNTIME "" PARENT_SCOPE)
  set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS "" PARENT_SCOPE)
  set(MSVC_RUNTIME_MODE "MD" PARENT_SCOPE)
  set(CMAKE_GENERATOR_PLATFORM "x64" PARENT_SCOPE)
  set(CMAKE_VS_PLATFORM_NAME "" PARENT_SCOPE)
  set(FLUTTER_TARGET_PLATFORM "" PARENT_SCOPE)
  set(CMAKE_BUILD_TYPE "" PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_run_expect_failure script_body expected_substring name)
  set(_case_dir "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/failure_cases")
  file(MAKE_DIRECTORY "${_case_dir}")
  string(RANDOM LENGTH 8 _case_id)
  set(_case_file "${_case_dir}/${_case_id}.cmake")
  file(WRITE "${_case_file}"
    "include(\"${FIREBASE_CPP_SDK_TEST_DIR}/firebase_cpp_sdk.cmake\")\n${script_body}\n")
  execute_process(
    COMMAND ${CMAKE_COMMAND} -P "${_case_file}"
    RESULT_VARIABLE _result
    OUTPUT_VARIABLE _output
    ERROR_VARIABLE _error)
  set(_combined "${_output}${_error}")
  if(_result EQUAL 0)
    firebase_cpp_sdk_test_fail("${name}: expected failure, but the script succeeded")
    set(FIREBASE_CPP_SDK_TEST_FAILURES "${FIREBASE_CPP_SDK_TEST_FAILURES}" PARENT_SCOPE)
    set(FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT}" PARENT_SCOPE)
    return()
  endif()
  string(FIND "${_combined}" "${expected_substring}" _found)
  if(_found EQUAL -1)
    firebase_cpp_sdk_test_fail("${name}: missing '${expected_substring}' in: ${_combined}")
    set(FIREBASE_CPP_SDK_TEST_FAILURES "${FIREBASE_CPP_SDK_TEST_FAILURES}" PARENT_SCOPE)
    set(FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT}" PARENT_SCOPE)
    return()
  endif()
  firebase_cpp_sdk_test_pass("${name}")
  set(FIREBASE_CPP_SDK_TEST_COUNT "${FIREBASE_CPP_SDK_TEST_COUNT}" PARENT_SCOPE)
endfunction()

if(DEFINED ENV{FIREBASE_CPP_SDK_TEST_WORK_DIR} AND NOT "$ENV{FIREBASE_CPP_SDK_TEST_WORK_DIR}" STREQUAL "")
  set(FIREBASE_CPP_SDK_TEST_WORK_DIR "$ENV{FIREBASE_CPP_SDK_TEST_WORK_DIR}")
elseif(DEFINED ENV{TMPDIR} AND NOT "$ENV{TMPDIR}" STREQUAL "")
  set(FIREBASE_CPP_SDK_TEST_WORK_DIR "$ENV{TMPDIR}/firebase_cpp_sdk_extract_test")
elseif(DEFINED ENV{TEMP} AND NOT "$ENV{TEMP}" STREQUAL "")
  set(FIREBASE_CPP_SDK_TEST_WORK_DIR "$ENV{TEMP}/firebase_cpp_sdk_extract_test")
else()
  set(FIREBASE_CPP_SDK_TEST_WORK_DIR "/tmp/firebase_cpp_sdk_extract_test")
endif()
file(REMOVE_RECURSE "${FIREBASE_CPP_SDK_TEST_WORK_DIR}")
file(MAKE_DIRECTORY "${FIREBASE_CPP_SDK_TEST_WORK_DIR}")

set(_zip "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/firebase_cpp_sdk_windows_mock.zip")
firebase_cpp_sdk_create_mock_zip("${FIREBASE_CPP_SDK_TEST_WORK_DIR}" "${_zip}")

# --- resolve settings: default keeps full extract ---
firebase_cpp_sdk_reset_options()
firebase_cpp_sdk_resolve_settings()
firebase_cpp_sdk_assert_equal("${FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED}" "FALSE"
  "default selective extract is off")
firebase_cpp_sdk_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED}" "Debug;Release"
  "default configs keep Debug and Release")

# --- architecture detection ---
firebase_cpp_sdk_reset_options()
set(CMAKE_GENERATOR_PLATFORM "Win32")
firebase_cpp_sdk_detect_arch(_detected_arch)
firebase_cpp_sdk_assert_equal("${_detected_arch}" "x86" "Win32 maps to x86")

firebase_cpp_sdk_reset_options()
set(CMAKE_GENERATOR_PLATFORM "x64")
firebase_cpp_sdk_detect_arch(_detected_arch)
firebase_cpp_sdk_assert_equal("${_detected_arch}" "x64" "x64 generator platform")

firebase_cpp_sdk_reset_options()
set(FLUTTER_TARGET_PLATFORM "windows-x64")
set(CMAKE_GENERATOR_PLATFORM "")
firebase_cpp_sdk_detect_arch(_detected_arch)
firebase_cpp_sdk_assert_equal("${_detected_arch}" "x64" "Flutter windows-x64 platform")

firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_EXTRACT_ARCH "x86")
firebase_cpp_sdk_detect_arch(_detected_arch)
firebase_cpp_sdk_assert_equal("${_detected_arch}" "x86" "explicit extract arch override")

# --- build type mapping ---
firebase_cpp_sdk_map_build_type("Debug" _mapped)
firebase_cpp_sdk_assert_equal("${_mapped}" "Debug" "Debug maps to Debug libraries")
firebase_cpp_sdk_map_build_type("Profile" _mapped)
firebase_cpp_sdk_assert_equal("${_mapped}" "Release" "Profile maps to Release libraries")
firebase_cpp_sdk_map_build_type("Release" _mapped)
firebase_cpp_sdk_assert_equal("${_mapped}" "Release" "Release maps to Release libraries")
firebase_cpp_sdk_map_build_type("RelWithDebInfo" _mapped)
firebase_cpp_sdk_assert_equal("${_mapped}" "Release" "RelWithDebInfo maps to Release libraries")
firebase_cpp_sdk_map_build_type("MinSizeRel" _mapped)
firebase_cpp_sdk_assert_equal("${_mapped}" "Release" "MinSizeRel maps to Release libraries")

# --- selective default keeps both configs for the current arch/runtime ---
firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
firebase_cpp_sdk_resolve_settings()
firebase_cpp_sdk_assert_equal("${FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED}" "TRUE"
  "selective extract opt-in")
firebase_cpp_sdk_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}" "x64"
  "selective extract uses x64")
firebase_cpp_sdk_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}" "MD"
  "selective extract uses MD runtime")
firebase_cpp_sdk_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED}" "Debug;Release"
  "selective extract keeps Debug and Release by default")

# --- default extract writes every architecture and runtime ---
firebase_cpp_sdk_reset_options()
set(_default_extracted "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/default_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_default_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_default_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "default extract keeps MD/x64/Release")
firebase_cpp_sdk_assert_exists(
  "${_default_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Debug/firebase_app.lib"
  "default extract keeps MD/x64/Debug")
firebase_cpp_sdk_assert_exists(
  "${_default_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x86/Debug/firebase_app.lib"
  "default extract keeps MT/x86/Debug")
firebase_cpp_sdk_assert_exists(
  "${_default_extracted}/firebase_cpp_sdk_windows/include/firebase/version.h"
  "default extract keeps headers")

# Cached default extract is reused.
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_default_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_default_extracted}/.firebase_cpp_sdk_extract_stamp"
  "default extract writes a cache stamp")

# --- selective extract keeps only the requested slice, both configs ---
firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(_selective_extracted "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/selective_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_selective_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_selective_extracted}/firebase_cpp_sdk_windows/CMakeLists.txt"
  "selective extract keeps CMakeLists.txt")
firebase_cpp_sdk_assert_exists(
  "${_selective_extracted}/firebase_cpp_sdk_windows/include/firebase/version.h"
  "selective extract keeps headers")
firebase_cpp_sdk_assert_exists(
  "${_selective_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Debug/firebase_app.lib"
  "selective extract keeps MD/x64/Debug")
firebase_cpp_sdk_assert_exists(
  "${_selective_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "selective extract keeps MD/x64/Release")
firebase_cpp_sdk_assert_missing(
  "${_selective_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x86/Release/firebase_app.lib"
  "selective extract drops x86")
firebase_cpp_sdk_assert_missing(
  "${_selective_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x64/Release/firebase_app.lib"
  "selective extract drops MT")

# --- architecture and runtime filters ---
firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(FIREBASE_CPP_SDK_EXTRACT_ARCH "x86")
set(MSVC_RUNTIME_MODE "MT")
set(_x86_extracted "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/x86_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_x86_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_x86_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x86/Debug/firebase_app.lib"
  "x86 MT Debug is extracted")
firebase_cpp_sdk_assert_exists(
  "${_x86_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x86/Release/firebase_app.lib"
  "x86 MT Release is extracted")
firebase_cpp_sdk_assert_missing(
  "${_x86_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "x86 MT extract drops MD/x64")

# --- opt-in single config ---
firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS "Release")
set(_release_extracted "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/release_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_release_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_release_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "Release-only extract keeps Release")
firebase_cpp_sdk_assert_missing(
  "${_release_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Debug/firebase_app.lib"
  "Release-only extract drops Debug")

# Switching to Debug re-extracts the missing configuration from the zip.
set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS "Debug")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_release_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_release_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Debug/firebase_app.lib"
  "switching config re-extracts Debug")
firebase_cpp_sdk_assert_missing(
  "${_release_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "switching config prunes unused Release")

# Profile is treated as Release.
firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS "Profile")
firebase_cpp_sdk_resolve_settings()
firebase_cpp_sdk_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED}" "Release"
  "Profile extract config maps to Release")

# CMAKE_BUILD_TYPE=Release adds Release when a Debug-only cache is reused.
firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS "Debug")
set(_switch_extracted "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/build_type_switch")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_switch_extracted}")
set(CMAKE_BUILD_TYPE "Release")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_switch_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_switch_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Debug/firebase_app.lib"
  "build type switch keeps requested Debug libraries")
firebase_cpp_sdk_assert_exists(
  "${_switch_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "build type switch extracts Release libraries")

# --- full extract can be pruned after opting in ---
firebase_cpp_sdk_reset_options()
set(_prune_extracted "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/prune_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_prune_extracted}")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_prune_extracted}")
firebase_cpp_sdk_assert_exists(
  "${_prune_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "pruning keeps the selected Release library")
firebase_cpp_sdk_assert_missing(
  "${_prune_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x64/Release/firebase_app.lib"
  "pruning removes unused runtime libraries")

# --- incomplete archive ---
set(_incomplete_root "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/incomplete_src")
file(REMOVE_RECURSE "${_incomplete_root}")
firebase_cpp_sdk_write_file("${_incomplete_root}/firebase_cpp_sdk_windows/CMakeLists.txt" "incomplete")
set(_incomplete_zip "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/incomplete.zip")
execute_process(
  COMMAND ${CMAKE_COMMAND} -E chdir "${_incomplete_root}"
          ${CMAKE_COMMAND} -E tar cf "${_incomplete_zip}" --format=zip firebase_cpp_sdk_windows
  RESULT_VARIABLE _incomplete_zip_result)
if(NOT _incomplete_zip_result EQUAL 0)
  firebase_cpp_sdk_test_fail("failed to create incomplete mock zip")
endif()
firebase_cpp_sdk_run_expect_failure(
  "set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT OFF)\nset(MSVC_RUNTIME_MODE MD)\nset(CMAKE_GENERATOR_PLATFORM x64)\nfirebase_cpp_sdk_ensure_extracted(\"${_incomplete_zip}\" \"${FIREBASE_CPP_SDK_TEST_WORK_DIR}/incomplete_extracted\")"
  "Firebase C++ SDK archive is incomplete"
  "incomplete archive is rejected")

# --- invalid options ---
firebase_cpp_sdk_run_expect_failure(
  "set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT maybe)\nfirebase_cpp_sdk_resolve_settings()"
  "Invalid boolean value"
  "invalid selective extract flag")
firebase_cpp_sdk_run_expect_failure(
  "set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT ON)\nset(FIREBASE_CPP_SDK_EXTRACT_ARCH sparc)\nfirebase_cpp_sdk_resolve_settings()"
  "Invalid Firebase C++ SDK architecture"
  "invalid extract architecture")
firebase_cpp_sdk_run_expect_failure(
  "set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT ON)\nset(FIREBASE_CPP_SDK_EXTRACT_CONFIGS Sanitize)\nfirebase_cpp_sdk_resolve_settings()"
  "Invalid FIREBASE_CPP_SDK_EXTRACT_CONFIGS"
  "invalid extract configuration")
firebase_cpp_sdk_run_expect_failure(
  "set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT ON)\nset(MSVC_RUNTIME_MODE MDd)\nfirebase_cpp_sdk_resolve_settings()"
  "Invalid MSVC runtime"
  "invalid MSVC runtime")
firebase_cpp_sdk_run_expect_failure(
  "set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT ON)\nset(CMAKE_GENERATOR_PLATFORM ARM64)\nfirebase_cpp_sdk_resolve_settings()"
  "does not include ARM64 libraries"
  "ARM64 selective extract is rejected")
firebase_cpp_sdk_run_expect_failure(
  "firebase_cpp_sdk_map_build_type(Sanitize _mapped)"
  "Unsupported CMAKE_BUILD_TYPE"
  "invalid build type")

# Environment variable opt-in.
firebase_cpp_sdk_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "")
# The helper reads ENV only when the CMake variable is empty.
# Drive that path through a nested script so the process environment is isolated.
set(_env_case "${FIREBASE_CPP_SDK_TEST_WORK_DIR}/env_opt_in.cmake")
file(WRITE "${_env_case}" "
include(\"${FIREBASE_CPP_SDK_TEST_DIR}/firebase_cpp_sdk.cmake\")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT \"\")
set(MSVC_RUNTIME_MODE MD)
set(CMAKE_GENERATOR_PLATFORM x64)
firebase_cpp_sdk_resolve_settings()
if(NOT FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED)
  message(FATAL_ERROR \"environment opt-in was not applied\")
endif()
")
execute_process(
  COMMAND ${CMAKE_COMMAND} -E env FIREBASE_CPP_SDK_SELECTIVE_EXTRACT=ON
          ${CMAKE_COMMAND} -P "${_env_case}"
  RESULT_VARIABLE _env_result
  ERROR_VARIABLE _env_error)
if(NOT _env_result EQUAL 0)
  firebase_cpp_sdk_test_fail("environment opt-in: ${_env_error}")
else()
  firebase_cpp_sdk_test_pass("environment variable enables selective extract")
endif()

if(FIREBASE_CPP_SDK_TEST_FAILURES GREATER 0)
  message(FATAL_ERROR
    "${FIREBASE_CPP_SDK_TEST_FAILURES} Firebase C++ SDK extract tests failed.")
endif()

message(STATUS
  "All ${FIREBASE_CPP_SDK_TEST_COUNT} Firebase C++ SDK extract tests passed.")
file(REMOVE_RECURSE "${FIREBASE_CPP_SDK_TEST_WORK_DIR}")
