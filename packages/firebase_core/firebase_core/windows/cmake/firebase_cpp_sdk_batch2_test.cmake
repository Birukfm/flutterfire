# Independent Batch 2 edge-case tests for Windows Firebase C++ SDK extraction.
# These cases are intentionally different from firebase_cpp_sdk_test.cmake.
# Run with:
#   cmake -P packages/firebase_core/firebase_core/windows/cmake/firebase_cpp_sdk_batch2_test.cmake

cmake_minimum_required(VERSION 3.14)

get_filename_component(FIREBASE_CPP_SDK_BATCH2_DIR "${CMAKE_CURRENT_LIST_FILE}" DIRECTORY)
include("${FIREBASE_CPP_SDK_BATCH2_DIR}/firebase_cpp_sdk.cmake")

set(FIREBASE_CPP_SDK_BATCH2_FAILURES 0)
set(FIREBASE_CPP_SDK_BATCH2_COUNT 0)

function(firebase_cpp_sdk_batch2_fail message)
  math(EXPR FIREBASE_CPP_SDK_BATCH2_FAILURES "${FIREBASE_CPP_SDK_BATCH2_FAILURES} + 1")
  set(FIREBASE_CPP_SDK_BATCH2_FAILURES "${FIREBASE_CPP_SDK_BATCH2_FAILURES}" PARENT_SCOPE)
  message(SEND_ERROR "FAIL: ${message}")
endfunction()

function(firebase_cpp_sdk_batch2_pass name)
  math(EXPR FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT} + 1")
  set(FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT}" PARENT_SCOPE)
  message(STATUS "PASS: ${name}")
endfunction()

function(firebase_cpp_sdk_batch2_assert_equal actual expected name)
  if(NOT "${actual}" STREQUAL "${expected}")
    firebase_cpp_sdk_batch2_fail("${name}: expected '${expected}', got '${actual}'")
    set(FIREBASE_CPP_SDK_BATCH2_FAILURES "${FIREBASE_CPP_SDK_BATCH2_FAILURES}" PARENT_SCOPE)
  else()
    firebase_cpp_sdk_batch2_pass("${name}")
    set(FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT}" PARENT_SCOPE)
  endif()
endfunction()

function(firebase_cpp_sdk_batch2_assert_exists path name)
  if(NOT EXISTS "${path}")
    firebase_cpp_sdk_batch2_fail("${name}: missing ${path}")
    set(FIREBASE_CPP_SDK_BATCH2_FAILURES "${FIREBASE_CPP_SDK_BATCH2_FAILURES}" PARENT_SCOPE)
  else()
    firebase_cpp_sdk_batch2_pass("${name}")
    set(FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT}" PARENT_SCOPE)
  endif()
endfunction()

function(firebase_cpp_sdk_batch2_assert_missing path name)
  if(EXISTS "${path}")
    firebase_cpp_sdk_batch2_fail("${name}: unexpected ${path}")
    set(FIREBASE_CPP_SDK_BATCH2_FAILURES "${FIREBASE_CPP_SDK_BATCH2_FAILURES}" PARENT_SCOPE)
  else()
    firebase_cpp_sdk_batch2_pass("${name}")
    set(FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT}" PARENT_SCOPE)
  endif()
endfunction()

function(firebase_cpp_sdk_batch2_write_file path contents)
  get_filename_component(_dir "${path}" DIRECTORY)
  file(MAKE_DIRECTORY "${_dir}")
  file(WRITE "${path}" "${contents}")
endfunction()

function(firebase_cpp_sdk_batch2_create_mock_sdk sdk_root)
  firebase_cpp_sdk_batch2_write_file("${sdk_root}/CMakeLists.txt" "mock sdk")
  firebase_cpp_sdk_batch2_write_file("${sdk_root}/include/firebase/version.h" "mock header")
  firebase_cpp_sdk_batch2_write_file("${sdk_root}/readme.md" "mock readme")
  foreach(_runtime MD MT)
    foreach(_arch x86 x64)
      foreach(_config Debug Release)
        firebase_cpp_sdk_batch2_write_file(
          "${sdk_root}/libs/windows/VS2019/${_runtime}/${_arch}/${_config}/firebase_app.lib"
          "${_runtime}-${_arch}-${_config}")
      endforeach()
    endforeach()
  endforeach()
endfunction()

function(firebase_cpp_sdk_batch2_create_mock_zip work_dir zip_path)
  set(_sdk_parent "${work_dir}/sdk_src")
  file(REMOVE_RECURSE "${_sdk_parent}")
  firebase_cpp_sdk_batch2_create_mock_sdk("${_sdk_parent}/firebase_cpp_sdk_windows")
  execute_process(
    COMMAND ${CMAKE_COMMAND} -E chdir "${_sdk_parent}"
            ${CMAKE_COMMAND} -E tar cf "${zip_path}" --format=zip firebase_cpp_sdk_windows
    RESULT_VARIABLE _zip_result)
  if(NOT _zip_result EQUAL 0)
    message(FATAL_ERROR "Failed to create mock Firebase C++ SDK zip")
  endif()
endfunction()

function(firebase_cpp_sdk_batch2_reset_options)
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

function(firebase_cpp_sdk_batch2_run_script script_path extra_env result_var output_var)
  if(extra_env)
    execute_process(
      COMMAND ${CMAKE_COMMAND} -E env ${extra_env}
              ${CMAKE_COMMAND} -P "${script_path}"
      RESULT_VARIABLE _result
      OUTPUT_VARIABLE _output
      ERROR_VARIABLE _error)
  else()
    execute_process(
      COMMAND ${CMAKE_COMMAND} -P "${script_path}"
      RESULT_VARIABLE _result
      OUTPUT_VARIABLE _output
      ERROR_VARIABLE _error)
  endif()
  set(${result_var} "${_result}" PARENT_SCOPE)
  set(${output_var} "${_output}${_error}" PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_batch2_assert_resolved_configs configs expected name)
  string(RANDOM LENGTH 8 _case_id)
  set(_case_file "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/configs_${_case_id}.cmake")
  file(WRITE "${_case_file}" "
include(\"${FIREBASE_CPP_SDK_BATCH2_DIR}/firebase_cpp_sdk.cmake\")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT ON)
set(MSVC_RUNTIME_MODE MD)
set(CMAKE_GENERATOR_PLATFORM x64)
set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS \"${configs}\")
firebase_cpp_sdk_resolve_settings()
message(STATUS \"RESOLVED_CONFIGS=\${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED}\")
")
  firebase_cpp_sdk_batch2_run_script("${_case_file}" "" _result _output)
  if(NOT _result EQUAL 0)
    firebase_cpp_sdk_batch2_fail("${name}: resolve_settings failed for '${configs}': ${_output}")
    set(FIREBASE_CPP_SDK_BATCH2_FAILURES "${FIREBASE_CPP_SDK_BATCH2_FAILURES}" PARENT_SCOPE)
    set(FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT}" PARENT_SCOPE)
    return()
  endif()
  string(FIND "${_output}" "RESOLVED_CONFIGS=${expected}" _found)
  if(_found EQUAL -1)
    firebase_cpp_sdk_batch2_fail("${name}: expected RESOLVED_CONFIGS=${expected} in: ${_output}")
    set(FIREBASE_CPP_SDK_BATCH2_FAILURES "${FIREBASE_CPP_SDK_BATCH2_FAILURES}" PARENT_SCOPE)
    set(FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT}" PARENT_SCOPE)
    return()
  endif()
  firebase_cpp_sdk_batch2_pass("${name}")
  set(FIREBASE_CPP_SDK_BATCH2_COUNT "${FIREBASE_CPP_SDK_BATCH2_COUNT}" PARENT_SCOPE)
endfunction()

if(DEFINED ENV{FIREBASE_CPP_SDK_BATCH2_WORK_DIR} AND NOT "$ENV{FIREBASE_CPP_SDK_BATCH2_WORK_DIR}" STREQUAL "")
  set(FIREBASE_CPP_SDK_BATCH2_WORK_DIR "$ENV{FIREBASE_CPP_SDK_BATCH2_WORK_DIR}")
elseif(DEFINED ENV{TMPDIR} AND NOT "$ENV{TMPDIR}" STREQUAL "")
  set(FIREBASE_CPP_SDK_BATCH2_WORK_DIR "$ENV{TMPDIR}/firebase_cpp_sdk_batch2_test")
elseif(DEFINED ENV{TEMP} AND NOT "$ENV{TEMP}" STREQUAL "")
  set(FIREBASE_CPP_SDK_BATCH2_WORK_DIR "$ENV{TEMP}/firebase_cpp_sdk_batch2_test")
else()
  set(FIREBASE_CPP_SDK_BATCH2_WORK_DIR "/tmp/firebase_cpp_sdk_batch2_test")
endif()
file(REMOVE_RECURSE "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}")
file(MAKE_DIRECTORY "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}")

set(_zip "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/firebase_cpp_sdk_windows_mock.zip")
firebase_cpp_sdk_batch2_create_mock_zip("${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}" "${_zip}")

# --- case-insensitive and whitespace-tolerant extract configs ---
firebase_cpp_sdk_batch2_assert_resolved_configs("debug;release" "Debug;Release"
  "lowercase debug;release configs are accepted")
firebase_cpp_sdk_batch2_assert_resolved_configs("DEBUG" "Debug"
  "uppercase DEBUG config is accepted")
firebase_cpp_sdk_batch2_assert_resolved_configs("Release" "Release"
  "canonical Release config is accepted")
firebase_cpp_sdk_batch2_assert_resolved_configs("Profile" "Release"
  "Profile extract config maps to Release libraries")
firebase_cpp_sdk_batch2_assert_resolved_configs("RelWithDebInfo" "Release"
  "RelWithDebInfo extract config maps to Release libraries")
firebase_cpp_sdk_batch2_assert_resolved_configs(" Debug ; Release ;" "Debug;Release"
  "whitespace and trailing separators in extract configs are ignored")
firebase_cpp_sdk_batch2_assert_resolved_configs("Release;Release;Profile" "Release"
  "duplicate extract configs collapse to a single Release entry")
firebase_cpp_sdk_batch2_assert_resolved_configs("Debug,Release" "Debug;Release"
  "comma-separated extract configs are accepted")

# --- runtime and architecture aliases used by Windows generators ---
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(MSVC_RUNTIME_MODE "md")
set(CMAKE_GENERATOR_PLATFORM "AMD64")
firebase_cpp_sdk_resolve_settings()
firebase_cpp_sdk_batch2_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}" "MD"
  "lowercase md runtime is normalized to MD")
firebase_cpp_sdk_batch2_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}" "x64"
  "AMD64 generator platform maps to x64")

firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(FIREBASE_CPP_SDK_EXTRACT_RUNTIME "mt")
set(FIREBASE_CPP_SDK_EXTRACT_ARCH "Win32")
firebase_cpp_sdk_resolve_settings()
firebase_cpp_sdk_batch2_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}" "MT"
  "explicit mt runtime override is normalized to MT")
firebase_cpp_sdk_batch2_assert_equal("${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}" "x86"
  "Win32 extract arch override maps to x86")

# --- env var vs CMake variable precedence ---
set(_precedence_script "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/precedence_cmake_wins.cmake")
file(WRITE "${_precedence_script}" "
include(\"${FIREBASE_CPP_SDK_BATCH2_DIR}/firebase_cpp_sdk.cmake\")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT OFF)
set(MSVC_RUNTIME_MODE MD)
set(CMAKE_GENERATOR_PLATFORM x64)
firebase_cpp_sdk_resolve_settings()
if(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED)
  message(FATAL_ERROR \"CMake OFF did not override environment ON\")
endif()
")
firebase_cpp_sdk_batch2_run_script(
  "${_precedence_script}"
  "FIREBASE_CPP_SDK_SELECTIVE_EXTRACT=ON"
  _precedence_result
  _precedence_output)
if(NOT _precedence_result EQUAL 0)
  firebase_cpp_sdk_batch2_fail("CMake OFF should override env ON: ${_precedence_output}")
else()
  firebase_cpp_sdk_batch2_pass("CMake variable OFF overrides environment ON")
endif()

set(_precedence_on_script "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/precedence_cmake_on.cmake")
file(WRITE "${_precedence_on_script}" "
include(\"${FIREBASE_CPP_SDK_BATCH2_DIR}/firebase_cpp_sdk.cmake\")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT ON)
set(MSVC_RUNTIME_MODE MD)
set(CMAKE_GENERATOR_PLATFORM x64)
firebase_cpp_sdk_resolve_settings()
if(NOT FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED)
  message(FATAL_ERROR \"CMake ON did not override environment OFF\")
endif()
")
firebase_cpp_sdk_batch2_run_script(
  "${_precedence_on_script}"
  "FIREBASE_CPP_SDK_SELECTIVE_EXTRACT=OFF"
  _precedence_on_result
  _precedence_on_output)
if(NOT _precedence_on_result EQUAL 0)
  firebase_cpp_sdk_batch2_fail("CMake ON should override env OFF: ${_precedence_on_output}")
else()
  firebase_cpp_sdk_batch2_pass("CMake variable ON overrides environment OFF")
endif()

# option() wiring used by CMakeLists.txt: -D must beat a conflicting env var.
set(_option_src "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/option_project")
set(_option_build "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/option_build")
file(MAKE_DIRECTORY "${_option_src}")
file(WRITE "${_option_src}/CMakeLists.txt" "
cmake_minimum_required(VERSION 3.14)
project(firebase_cpp_sdk_option_probe NONE)
include(\"${FIREBASE_CPP_SDK_BATCH2_DIR}/firebase_cpp_sdk.cmake\")
firebase_cpp_sdk_read_env_or_var(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT _firebase_selective_default)
if(_firebase_selective_default STREQUAL \"\")
  set(_firebase_selective_default OFF)
endif()
option(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT
  \"Extract only the Firebase C++ SDK libraries needed for this Windows build\"
  \${_firebase_selective_default})
set(MSVC_RUNTIME_MODE MD)
set(CMAKE_GENERATOR_PLATFORM x64)
firebase_cpp_sdk_resolve_settings()
file(WRITE \"\${CMAKE_BINARY_DIR}/resolved.txt\" \"\${FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED}\")
")
execute_process(
  COMMAND ${CMAKE_COMMAND} -E env FIREBASE_CPP_SDK_SELECTIVE_EXTRACT=ON
          ${CMAKE_COMMAND} -S "${_option_src}" -B "${_option_build}"
          -DFIREBASE_CPP_SDK_SELECTIVE_EXTRACT=OFF
  RESULT_VARIABLE _option_result
  OUTPUT_VARIABLE _option_output
  ERROR_VARIABLE _option_error)
if(NOT _option_result EQUAL 0)
  firebase_cpp_sdk_batch2_fail("option() precedence configure failed: ${_option_output}${_option_error}")
elseif(NOT EXISTS "${_option_build}/resolved.txt")
  firebase_cpp_sdk_batch2_fail("option() precedence configure did not write resolved.txt")
else()
  file(READ "${_option_build}/resolved.txt" _option_resolved)
  firebase_cpp_sdk_batch2_assert_equal("${_option_resolved}" "FALSE"
    "-DFIREBASE_CPP_SDK_SELECTIVE_EXTRACT=OFF overrides environment ON")
endif()

set(_option_env_build "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/option_env_build")
execute_process(
  COMMAND ${CMAKE_COMMAND} -E env FIREBASE_CPP_SDK_SELECTIVE_EXTRACT=ON
          ${CMAKE_COMMAND} -S "${_option_src}" -B "${_option_env_build}"
  RESULT_VARIABLE _option_env_result
  OUTPUT_VARIABLE _option_env_output
  ERROR_VARIABLE _option_env_error)
if(NOT _option_env_result EQUAL 0)
  firebase_cpp_sdk_batch2_fail("environment option() configure failed: ${_option_env_output}${_option_env_error}")
elseif(NOT EXISTS "${_option_env_build}/resolved.txt")
  firebase_cpp_sdk_batch2_fail("environment option() configure did not write resolved.txt")
else()
  file(READ "${_option_env_build}/resolved.txt" _option_env_resolved)
  firebase_cpp_sdk_batch2_assert_equal("${_option_env_resolved}" "TRUE"
    "environment ON enables selective extract when -D is omitted")
endif()

# --- spaces and special characters in cache/build paths ---
set(_space_root "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/John Doe/App Data/firebase cache")
file(MAKE_DIRECTORY "${_space_root}")
set(_space_zip "${_space_root}/firebase_cpp_sdk_windows_mock.zip")
execute_process(
  COMMAND ${CMAKE_COMMAND} -E copy "${_zip}" "${_space_zip}"
  RESULT_VARIABLE _copy_result)
if(NOT _copy_result EQUAL 0)
  firebase_cpp_sdk_batch2_fail("failed to copy mock zip into a path with spaces")
endif()
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
firebase_cpp_sdk_ensure_extracted("${_space_zip}" "${_space_root}/extracted sdk")
firebase_cpp_sdk_batch2_assert_exists(
  "${_space_root}/extracted sdk/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "selective extract succeeds when the cache path contains spaces")
firebase_cpp_sdk_batch2_assert_exists(
  "${_space_root}/extracted sdk/firebase_cpp_sdk_windows/include/firebase/version.h"
  "headers extract into a cache path that contains spaces")

set(_special_root "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/user+name (test)&cache")
file(MAKE_DIRECTORY "${_special_root}")
set(_special_zip "${_special_root}/sdk mock.zip")
execute_process(
  COMMAND ${CMAKE_COMMAND} -E copy "${_zip}" "${_special_zip}"
  RESULT_VARIABLE _special_copy_result)
if(NOT _special_copy_result EQUAL 0)
  firebase_cpp_sdk_batch2_fail("failed to copy mock zip into a path with special characters")
endif()
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "OFF")
firebase_cpp_sdk_ensure_extracted("${_special_zip}" "${_special_root}/extracted")
firebase_cpp_sdk_batch2_assert_exists(
  "${_special_root}/extracted/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x86/Debug/firebase_app.lib"
  "full extract succeeds when the cache path contains special characters")

# --- switching selective extract back off must restore the full SDK ---
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(_toggle_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/toggle_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_toggle_extracted}")
firebase_cpp_sdk_batch2_assert_missing(
  "${_toggle_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x86/Debug/firebase_app.lib"
  "selective extract initially omits MT/x86/Debug")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "OFF")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_toggle_extracted}")
firebase_cpp_sdk_batch2_assert_exists(
  "${_toggle_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x86/Debug/firebase_app.lib"
  "turning selective extract off restores MT/x86/Debug")
firebase_cpp_sdk_batch2_assert_exists(
  "${_toggle_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x86/Release/firebase_app.lib"
  "turning selective extract off restores MD/x86/Release")
firebase_cpp_sdk_batch2_assert_exists(
  "${_toggle_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x64/Debug/firebase_app.lib"
  "turning selective extract off restores MT/x64/Debug")
if(EXISTS "${_toggle_extracted}/.firebase_cpp_sdk_extract_stamp")
  file(READ "${_toggle_extracted}/.firebase_cpp_sdk_extract_stamp" _toggle_stamp)
  string(FIND "${_toggle_stamp}" "selective=OFF" _toggle_stamp_off)
  if(_toggle_stamp_off EQUAL -1)
    firebase_cpp_sdk_batch2_fail("stamp after turning selective extract off still records selective=ON: ${_toggle_stamp}")
  else()
    firebase_cpp_sdk_batch2_pass("stamp after turning selective extract off records selective=OFF")
  endif()
else()
  firebase_cpp_sdk_batch2_fail("stamp missing after turning selective extract off")
endif()

# Switching off after an x86-only extract must also restore x64 libraries.
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(FIREBASE_CPP_SDK_EXTRACT_ARCH "x86")
set(_toggle_x86_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/toggle_x86_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_toggle_x86_extracted}")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "OFF")
set(FIREBASE_CPP_SDK_EXTRACT_ARCH "")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_toggle_x86_extracted}")
firebase_cpp_sdk_batch2_assert_exists(
  "${_toggle_x86_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "turning selective extract off after an x86 extract restores MD/x64/Release")
firebase_cpp_sdk_batch2_assert_exists(
  "${_toggle_x86_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MT/x86/Debug/firebase_app.lib"
  "turning selective extract off after an x86 extract restores MT/x86/Debug")

# --- partial extraction recovery ---
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(_repair_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/repair_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_repair_extracted}")
file(REMOVE "${_repair_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_repair_extracted}")
firebase_cpp_sdk_batch2_assert_exists(
  "${_repair_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "missing Release library is restored from a cached zip")

firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(_stamp_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/stamp_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_stamp_extracted}")
file(WRITE "${_stamp_extracted}/.firebase_cpp_sdk_extract_stamp" "not-a-valid-stamp")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_stamp_extracted}")
firebase_cpp_sdk_batch2_assert_exists(
  "${_stamp_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Debug/firebase_app.lib"
  "corrupted stamp does not invalidate a complete extract")
file(READ "${_stamp_extracted}/.firebase_cpp_sdk_extract_stamp" _rewritten_stamp)
string(FIND "${_rewritten_stamp}" "selective=ON" _rewritten_stamp_on)
if(_rewritten_stamp_on EQUAL -1)
  firebase_cpp_sdk_batch2_fail("corrupted stamp was not rewritten: ${_rewritten_stamp}")
else()
  firebase_cpp_sdk_batch2_pass("corrupted stamp is rewritten after a cache hit")
endif()

# Incomplete extract with no zip must fail without deleting remaining SDK files,
# so restoring the zip later can still repair the cache.
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(_orphan_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/orphan_extracted")
set(_orphan_zip "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/orphan.zip")
execute_process(COMMAND ${CMAKE_COMMAND} -E copy "${_zip}" "${_orphan_zip}")
firebase_cpp_sdk_ensure_extracted("${_orphan_zip}" "${_orphan_extracted}")
file(REMOVE "${_orphan_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib")
file(REMOVE "${_orphan_zip}")
set(_orphan_script "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/orphan_repair.cmake")
file(WRITE "${_orphan_script}" "
include(\"${FIREBASE_CPP_SDK_BATCH2_DIR}/firebase_cpp_sdk.cmake\")
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT ON)
set(MSVC_RUNTIME_MODE MD)
set(CMAKE_GENERATOR_PLATFORM x64)
firebase_cpp_sdk_ensure_extracted(\"${_orphan_zip}\" \"${_orphan_extracted}\")
")
firebase_cpp_sdk_batch2_run_script("${_orphan_script}" "" _orphan_result _orphan_output)
if(_orphan_result EQUAL 0)
  firebase_cpp_sdk_batch2_fail("repair without a zip should fail when a library is missing")
else()
  firebase_cpp_sdk_batch2_pass("repair without a zip fails when a library is missing")
endif()
firebase_cpp_sdk_batch2_assert_exists(
  "${_orphan_extracted}/firebase_cpp_sdk_windows/CMakeLists.txt"
  "failed repair without a zip keeps remaining SDK files")
firebase_cpp_sdk_batch2_assert_exists(
  "${_orphan_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Debug/firebase_app.lib"
  "failed repair without a zip keeps the remaining Debug library")

# A leftover extracted.part directory from an interrupted extract must not block recovery.
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(_part_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/part_extracted")
file(MAKE_DIRECTORY "${_part_extracted}.part/junk")
file(WRITE "${_part_extracted}.part/junk/partial.txt" "interrupted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_part_extracted}")
firebase_cpp_sdk_batch2_assert_exists(
  "${_part_extracted}/firebase_cpp_sdk_windows/CMakeLists.txt"
  "interrupted .part directory does not block a later extract")
firebase_cpp_sdk_batch2_assert_missing(
  "${_part_extracted}.part"
  "successful extract removes the leftover .part directory")

# Complete cache remains usable after the zip is deleted.
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(_nozip_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/nozip_extracted")
set(_nozip_zip "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/nozip.zip")
execute_process(COMMAND ${CMAKE_COMMAND} -E copy "${_zip}" "${_nozip_zip}")
firebase_cpp_sdk_ensure_extracted("${_nozip_zip}" "${_nozip_extracted}")
file(REMOVE "${_nozip_zip}")
firebase_cpp_sdk_ensure_extracted("${_nozip_zip}" "${_nozip_extracted}")
firebase_cpp_sdk_batch2_assert_exists(
  "${_nozip_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "complete selective cache is reused after the zip is deleted")

# CMAKE_BUILD_TYPE=Profile must pull Release libraries into a Debug-only cache.
firebase_cpp_sdk_batch2_reset_options()
set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT "ON")
set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS "Debug")
set(_profile_extracted "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}/profile_extracted")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_profile_extracted}")
set(CMAKE_BUILD_TYPE "Profile")
firebase_cpp_sdk_ensure_extracted("${_zip}" "${_profile_extracted}")
firebase_cpp_sdk_batch2_assert_exists(
  "${_profile_extracted}/firebase_cpp_sdk_windows/libs/windows/VS2019/MD/x64/Release/firebase_app.lib"
  "Profile build type extracts Release libraries from a Debug-only cache")

if(FIREBASE_CPP_SDK_BATCH2_FAILURES GREATER 0)
  message(FATAL_ERROR
    "${FIREBASE_CPP_SDK_BATCH2_FAILURES} Firebase C++ SDK Batch 2 extract tests failed.")
endif()

message(STATUS
  "All ${FIREBASE_CPP_SDK_BATCH2_COUNT} Firebase C++ SDK Batch 2 extract tests passed.")
file(REMOVE_RECURSE "${FIREBASE_CPP_SDK_BATCH2_WORK_DIR}")
