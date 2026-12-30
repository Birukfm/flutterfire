# Download, cache, and extract helpers for the Firebase C++ SDK on Windows.
# Compatible with CMake 3.14, which is the minimum required by Flutter Windows
# plugins. Selective extraction uses `cmake -E tar` so unused architectures,
# MSVC runtimes, and build configurations never land on disk.

set(FIREBASE_CPP_SDK_ROOT_NAME "firebase_cpp_sdk_windows")
set(FIREBASE_CPP_SDK_VS_VERSION "VS2019")
set(FIREBASE_CPP_SDK_STAMP_NAME ".firebase_cpp_sdk_extract_stamp")

function(firebase_cpp_sdk_parse_bool input out_var)
  string(TOUPPER "${input}" _upper)
  if(_upper MATCHES "^(ON|TRUE|YES|1)$")
    set(${out_var} TRUE PARENT_SCOPE)
  elseif(_upper STREQUAL "" OR _upper MATCHES "^(OFF|FALSE|NO|0)$")
    set(${out_var} FALSE PARENT_SCOPE)
  else()
    message(FATAL_ERROR
      "Invalid boolean value '${input}'. Use ON or OFF.")
  endif()
endfunction()

function(firebase_cpp_sdk_normalize_arch input out_var)
  string(TOLOWER "${input}" _arch)
  if(_arch STREQUAL "win32" OR _arch STREQUAL "x86" OR _arch STREQUAL "i386")
    set(${out_var} "x86" PARENT_SCOPE)
  elseif(_arch STREQUAL "x64" OR _arch STREQUAL "amd64" OR _arch STREQUAL "x86_64")
    set(${out_var} "x64" PARENT_SCOPE)
  elseif(_arch STREQUAL "arm64" OR _arch STREQUAL "aarch64")
    set(${out_var} "arm64" PARENT_SCOPE)
  elseif(_arch STREQUAL "")
    set(${out_var} "" PARENT_SCOPE)
  else()
    message(FATAL_ERROR
      "Invalid Firebase C++ SDK architecture '${input}'. Use x86 or x64.")
  endif()
endfunction()

function(firebase_cpp_sdk_map_build_type build_type out_var)
  if(build_type STREQUAL "")
    set(${out_var} "" PARENT_SCOPE)
  elseif(build_type STREQUAL "Debug")
    set(${out_var} "Debug" PARENT_SCOPE)
  elseif(build_type STREQUAL "Profile"
      OR build_type STREQUAL "Release"
      OR build_type STREQUAL "RelWithDebInfo"
      OR build_type STREQUAL "MinSizeRel")
    set(${out_var} "Release" PARENT_SCOPE)
  else()
    message(FATAL_ERROR
      "Unsupported CMAKE_BUILD_TYPE '${build_type}' for Firebase C++ SDK extraction.")
  endif()
endfunction()

function(firebase_cpp_sdk_detect_arch out_var)
  if(FIREBASE_CPP_SDK_EXTRACT_ARCH)
    firebase_cpp_sdk_normalize_arch("${FIREBASE_CPP_SDK_EXTRACT_ARCH}" _arch)
  elseif(CMAKE_GENERATOR_PLATFORM)
    firebase_cpp_sdk_normalize_arch("${CMAKE_GENERATOR_PLATFORM}" _arch)
  elseif(CMAKE_VS_PLATFORM_NAME)
    firebase_cpp_sdk_normalize_arch("${CMAKE_VS_PLATFORM_NAME}" _arch)
  elseif(FLUTTER_TARGET_PLATFORM)
    if(FLUTTER_TARGET_PLATFORM STREQUAL "windows-x64")
      set(_arch "x64")
    elseif(FLUTTER_TARGET_PLATFORM STREQUAL "windows-arm64")
      set(_arch "arm64")
    elseif(FLUTTER_TARGET_PLATFORM STREQUAL "windows-x86")
      set(_arch "x86")
    else()
      set(_arch "")
    endif()
  elseif(DEFINED CMAKE_SIZEOF_VOID_P AND CMAKE_SIZEOF_VOID_P EQUAL 4)
    set(_arch "x86")
  else()
    set(_arch "x64")
  endif()

  if(_arch STREQUAL "")
    set(_arch "x64")
  endif()
  set(${out_var} "${_arch}" PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_read_env_or_var var_name out_var)
  if(DEFINED ${var_name} AND NOT "${${var_name}}" STREQUAL "")
    set(${out_var} "${${var_name}}" PARENT_SCOPE)
  elseif(DEFINED ENV{${var_name}} AND NOT "$ENV{${var_name}}" STREQUAL "")
    set(${out_var} "$ENV{${var_name}}" PARENT_SCOPE)
  else()
    set(${out_var} "" PARENT_SCOPE)
  endif()
endfunction()

function(firebase_cpp_sdk_resolve_settings)
  firebase_cpp_sdk_read_env_or_var(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT _selective_raw)
  if(_selective_raw STREQUAL "")
    set(_selective_raw "OFF")
  endif()
  firebase_cpp_sdk_parse_bool("${_selective_raw}" _selective)

  firebase_cpp_sdk_read_env_or_var(FIREBASE_CPP_SDK_EXTRACT_ARCH _arch_override)
  firebase_cpp_sdk_read_env_or_var(FIREBASE_CPP_SDK_EXTRACT_RUNTIME _runtime_override)
  firebase_cpp_sdk_read_env_or_var(FIREBASE_CPP_SDK_EXTRACT_CONFIGS _configs_raw)

  if(_arch_override)
    set(FIREBASE_CPP_SDK_EXTRACT_ARCH "${_arch_override}")
  endif()

  firebase_cpp_sdk_detect_arch(_arch)

  if(_runtime_override)
    set(_runtime "${_runtime_override}")
  elseif(MSVC_RUNTIME_MODE)
    set(_runtime "${MSVC_RUNTIME_MODE}")
  else()
    set(_runtime "MD")
  endif()
  string(TOUPPER "${_runtime}" _runtime)

  if(_configs_raw)
    string(REPLACE "," ";" _configs "${_configs_raw}")
  else()
    set(_configs "")
  endif()

  set(_normalized_configs "")
  foreach(_config ${_configs})
    string(STRIP "${_config}" _config)
    if(_config STREQUAL "")
      # Skip empty entries from trailing separators.
    elseif(_config STREQUAL "Debug" OR _config STREQUAL "Release")
      list(APPEND _normalized_configs "${_config}")
    elseif(_config STREQUAL "Profile")
      list(APPEND _normalized_configs "Release")
    else()
      message(FATAL_ERROR
        "Invalid FIREBASE_CPP_SDK_EXTRACT_CONFIGS value '${_config}'. Use Debug, Release, or Profile.")
    endif()
  endforeach()
  if(_normalized_configs)
    list(REMOVE_DUPLICATES _normalized_configs)
  endif()

  if(_arch_override)
    firebase_cpp_sdk_normalize_arch("${_arch_override}" _validated_arch)
    if(_validated_arch STREQUAL "")
      message(FATAL_ERROR "FIREBASE_CPP_SDK_EXTRACT_ARCH must be x86 or x64.")
    endif()
  endif()

  if(_selective)
    if(NOT _runtime STREQUAL "MD" AND NOT _runtime STREQUAL "MT")
      message(FATAL_ERROR
        "Invalid MSVC runtime '${_runtime}' for selective Firebase C++ SDK extraction. Use MD or MT.")
    endif()
    if(_arch STREQUAL "arm64")
      message(FATAL_ERROR
        "The Firebase C++ SDK Windows archive does not include ARM64 libraries. Selective extraction supports x86 and x64.")
    endif()
    if(NOT _arch STREQUAL "x86" AND NOT _arch STREQUAL "x64")
      message(FATAL_ERROR
        "Invalid Firebase C++ SDK architecture '${_arch}'. Use x86 or x64.")
    endif()

    if(_normalized_configs)
      set(_required_configs "${_normalized_configs}")
    else()
      # Keep Debug and Release so Visual Studio multi-config generators can
      # switch between Debug, Profile, and Release without extracting again.
      set(_required_configs "Debug;Release")
    endif()

    firebase_cpp_sdk_map_build_type("${CMAKE_BUILD_TYPE}" _build_config)
    if(_build_config)
      list(FIND _required_configs "${_build_config}" _build_config_index)
      if(_build_config_index EQUAL -1)
        # A later single-config build asked for a configuration that was not
        # extracted. Add it so the next extract or repair step can recover.
        list(APPEND _required_configs "${_build_config}")
      endif()
    endif()
  else()
    set(_required_configs "Debug;Release")
    set(_runtime_for_check "MD")
    set(_arch_for_check "x64")
  endif()

  if(_selective)
    set(_runtime_for_check "${_runtime}")
    set(_arch_for_check "${_arch}")
  endif()

  set(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED "${_selective}" PARENT_SCOPE)
  set(FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED "${_arch_for_check}" PARENT_SCOPE)
  set(FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED "${_runtime_for_check}" PARENT_SCOPE)
  set(FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED "${_required_configs}" PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_stamp_text out_var)
  set(_selective_flag "OFF")
  if(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED)
    set(_selective_flag "ON")
  endif()
  set(${out_var}
    "selective=${_selective_flag}\narch=${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}\nruntime=${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}\nconfigs=${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED}\n"
    PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_library_path sdk_dir runtime arch config out_var)
  set(${out_var}
    "${sdk_dir}/libs/windows/${FIREBASE_CPP_SDK_VS_VERSION}/${runtime}/${arch}/${config}/firebase_app.lib"
    PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_is_complete extracted_path out_var)
  set(_sdk_dir "${extracted_path}/${FIREBASE_CPP_SDK_ROOT_NAME}")
  if(NOT EXISTS "${_sdk_dir}/CMakeLists.txt")
    set(${out_var} FALSE PARENT_SCOPE)
    return()
  endif()

  foreach(_config ${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED})
    firebase_cpp_sdk_library_path(
      "${_sdk_dir}"
      "${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}"
      "${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}"
      "${_config}"
      _library_path)
    if(NOT EXISTS "${_library_path}")
      set(${out_var} FALSE PARENT_SCOPE)
      return()
    endif()
  endforeach()

  set(${out_var} TRUE PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_list_archive zip_path out_var)
  execute_process(
    COMMAND ${CMAKE_COMMAND} -E tar tf "${zip_path}"
    RESULT_VARIABLE _list_result
    OUTPUT_VARIABLE _listing
    ERROR_VARIABLE _list_error
    OUTPUT_STRIP_TRAILING_WHITESPACE)
  if(NOT _list_result EQUAL 0)
    message(FATAL_ERROR "Failed to list Firebase C++ SDK archive: ${_list_error}")
  endif()
  string(REPLACE "\r\n" "\n" _listing "${_listing}")
  string(REPLACE "\n" ";" _members "${_listing}")
  set(${out_var} "${_members}" PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_collect_extract_members zip_path out_var)
  firebase_cpp_sdk_list_archive("${zip_path}" _members)
  set(_top_level "")
  foreach(_member ${_members})
    if(_member MATCHES "^${FIREBASE_CPP_SDK_ROOT_NAME}/([^/]+)")
      set(_child "${CMAKE_MATCH_1}")
      if(NOT _child STREQUAL "libs")
        list(APPEND _top_level "${FIREBASE_CPP_SDK_ROOT_NAME}/${_child}")
      endif()
    endif()
  endforeach()
  if(_top_level)
    list(REMOVE_DUPLICATES _top_level)
  endif()

  set(_extract_members "${_top_level}")
  if(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED)
    foreach(_config ${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED})
      list(APPEND _extract_members
        "${FIREBASE_CPP_SDK_ROOT_NAME}/libs/windows/${FIREBASE_CPP_SDK_VS_VERSION}/${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}/${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}/${_config}")
    endforeach()
  else()
    list(APPEND _extract_members "${FIREBASE_CPP_SDK_ROOT_NAME}/libs")
  endif()
  set(${out_var} "${_extract_members}" PARENT_SCOPE)
endfunction()

function(firebase_cpp_sdk_extract_members zip_path destination members)
  get_filename_component(_zip_absolute "${zip_path}" ABSOLUTE)
  get_filename_component(_destination_absolute "${destination}" ABSOLUTE)
  file(MAKE_DIRECTORY "${_destination_absolute}")
  execute_process(
    COMMAND ${CMAKE_COMMAND} -E chdir "${_destination_absolute}"
            ${CMAKE_COMMAND} -E tar xf "${_zip_absolute}" ${members}
    RESULT_VARIABLE _extract_result
    ERROR_VARIABLE _extract_error)
  if(NOT _extract_result EQUAL 0)
    message(FATAL_ERROR "Failed to extract Firebase C++ SDK archive: ${_extract_error}")
  endif()
endfunction()

function(firebase_cpp_sdk_extract_archive zip_path destination)
  if(FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED)
    firebase_cpp_sdk_collect_extract_members("${zip_path}" _members)
    firebase_cpp_sdk_extract_members("${zip_path}" "${destination}" "${_members}")
  else()
    file(MAKE_DIRECTORY "${destination}")
    file(ARCHIVE_EXTRACT INPUT "${zip_path}" DESTINATION "${destination}")
  endif()
endfunction()

function(firebase_cpp_sdk_prune_unused extracted_path)
  if(NOT FIREBASE_CPP_SDK_SELECTIVE_EXTRACT_RESOLVED)
    return()
  endif()

  set(_vs_dir
    "${extracted_path}/${FIREBASE_CPP_SDK_ROOT_NAME}/libs/windows/${FIREBASE_CPP_SDK_VS_VERSION}")
  if(NOT EXISTS "${_vs_dir}")
    return()
  endif()

  file(GLOB _runtime_entries RELATIVE "${_vs_dir}" "${_vs_dir}/*")
  foreach(_runtime_entry ${_runtime_entries})
    set(_runtime_path "${_vs_dir}/${_runtime_entry}")
    if(IS_DIRECTORY "${_runtime_path}")
      if(NOT _runtime_entry STREQUAL FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED)
        file(REMOVE_RECURSE "${_runtime_path}")
      else()
        file(GLOB _arch_entries RELATIVE "${_runtime_path}" "${_runtime_path}/*")
        foreach(_arch_entry ${_arch_entries})
          set(_arch_path "${_runtime_path}/${_arch_entry}")
          if(IS_DIRECTORY "${_arch_path}")
            if(NOT _arch_entry STREQUAL FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED)
              file(REMOVE_RECURSE "${_arch_path}")
            else()
              file(GLOB _config_entries RELATIVE "${_arch_path}" "${_arch_path}/*")
              foreach(_config_entry ${_config_entries})
                set(_config_path "${_arch_path}/${_config_entry}")
                if(IS_DIRECTORY "${_config_path}")
                  list(FIND FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED "${_config_entry}" _config_index)
                  if(_config_index EQUAL -1)
                    file(REMOVE_RECURSE "${_config_path}")
                  endif()
                endif()
              endforeach()
            endif()
          endif()
        endforeach()
      endif()
    endif()
  endforeach()
endfunction()

function(firebase_cpp_sdk_write_stamp extracted_path)
  firebase_cpp_sdk_stamp_text(_stamp)
  file(WRITE "${extracted_path}/${FIREBASE_CPP_SDK_STAMP_NAME}" "${_stamp}")
endfunction()

function(firebase_cpp_sdk_fail_incomplete zip_path extracted_part_path)
  if(EXISTS "${zip_path}")
    file(REMOVE "${zip_path}")
  endif()
  if(EXISTS "${extracted_part_path}")
    file(REMOVE_RECURSE "${extracted_part_path}")
  endif()
  message(FATAL_ERROR
    "Firebase C++ SDK archive is incomplete. Run the build again to download it again.")
endfunction()

function(firebase_cpp_sdk_repair_extracted zip_path extracted_path)
  set(_missing_members "")
  foreach(_config ${FIREBASE_CPP_SDK_EXTRACT_CONFIGS_RESOLVED})
    firebase_cpp_sdk_library_path(
      "${extracted_path}/${FIREBASE_CPP_SDK_ROOT_NAME}"
      "${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}"
      "${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}"
      "${_config}"
      _library_path)
    if(NOT EXISTS "${_library_path}")
      list(APPEND _missing_members
        "${FIREBASE_CPP_SDK_ROOT_NAME}/libs/windows/${FIREBASE_CPP_SDK_VS_VERSION}/${FIREBASE_CPP_SDK_EXTRACT_RUNTIME_RESOLVED}/${FIREBASE_CPP_SDK_EXTRACT_ARCH_RESOLVED}/${_config}")
    endif()
  endforeach()

  if(NOT EXISTS "${extracted_path}/${FIREBASE_CPP_SDK_ROOT_NAME}/CMakeLists.txt")
    firebase_cpp_sdk_collect_extract_members("${zip_path}" _all_members)
    set(_missing_members "${_all_members}")
  endif()

  if(_missing_members)
    firebase_cpp_sdk_extract_members("${zip_path}" "${extracted_path}" "${_missing_members}")
  endif()
endfunction()

function(firebase_cpp_sdk_ensure_extracted zip_path extracted_path)
  firebase_cpp_sdk_resolve_settings()

  if(EXISTS "${extracted_path}")
    firebase_cpp_sdk_is_complete("${extracted_path}" _complete)
    if(_complete)
      firebase_cpp_sdk_prune_unused("${extracted_path}")
      firebase_cpp_sdk_write_stamp("${extracted_path}")
      message(STATUS "Using cached extracted Firebase SDK")
      return()
    endif()

    if(EXISTS "${zip_path}")
      message(STATUS "Updating cached Firebase C++ SDK extraction")
      firebase_cpp_sdk_repair_extracted("${zip_path}" "${extracted_path}")
      firebase_cpp_sdk_prune_unused("${extracted_path}")
      firebase_cpp_sdk_is_complete("${extracted_path}" _repaired)
      if(_repaired)
        firebase_cpp_sdk_write_stamp("${extracted_path}")
        return()
      endif()
    endif()

    file(REMOVE_RECURSE "${extracted_path}")
  endif()

  set(_extracted_part "${extracted_path}.part")
  file(REMOVE_RECURSE "${_extracted_part}")
  file(MAKE_DIRECTORY "${_extracted_part}")
  firebase_cpp_sdk_extract_archive("${zip_path}" "${_extracted_part}")
  firebase_cpp_sdk_is_complete("${_extracted_part}" _extracted_complete)
  if(NOT _extracted_complete)
    firebase_cpp_sdk_fail_incomplete("${zip_path}" "${_extracted_part}")
  endif()
  file(RENAME "${_extracted_part}" "${extracted_path}")
  firebase_cpp_sdk_write_stamp("${extracted_path}")
endfunction()

function(firebase_cpp_sdk_download url destination)
  if(EXISTS "${destination}")
    message(STATUS "Using cached Firebase SDK zip file")
    return()
  endif()

  file(DOWNLOAD "${url}" "${destination}.part"
       SHOW_PROGRESS
       STATUS _download_status
       LOG _download_log)
  list(GET _download_status 0 _status_code)
  if(NOT _status_code EQUAL 0)
    file(REMOVE "${destination}.part")
    message(FATAL_ERROR "Download failed: ${_download_log}")
  endif()
  file(RENAME "${destination}.part" "${destination}")
endfunction()
