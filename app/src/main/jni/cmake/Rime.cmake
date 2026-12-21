# SPDX-FileCopyrightText: 2015 - 2024 Rime community
#
# SPDX-License-Identifier: GPL-3.0-or-later

# Lua's Android fseeko guard comes from patches/zime-lua-android.patch (Gradle applyZimeSourcePatches).
include("${CMAKE_CURRENT_LIST_DIR}/ZimePatches.cmake")
# Nine-key whole-word grammar scoring and host replay counters; the plugin copy below picks it up.
zime_apply_patch("${CMAKE_SOURCE_DIR}/librime-octagram" "${CMAKE_CURRENT_LIST_DIR}/OctagramT9.patch")

set(RIME_PLUGINS librime-octagram librime-predict librime-t9 zime_azookey)

foreach(plugin ${RIME_PLUGINS})
  file(COPY "${CMAKE_SOURCE_DIR}/${plugin}/"
       DESTINATION "${CMAKE_SOURCE_DIR}/librime/plugins/${plugin}")
endforeach()

# Lua filters let go of the translation they filter at once, lighter collector pacing; applied before the copy below.
zime_apply_patch("${CMAKE_SOURCE_DIR}/librime-lua" "${CMAKE_CURRENT_LIST_DIR}/LuaCollector.patch")
# Scripts, their OpenCC tables and reverse dictionaries come only from the deployed set in use (RimePaths.active).
zime_apply_patch("${CMAKE_SOURCE_DIR}/librime-lua" "${CMAKE_CURRENT_LIST_DIR}/LuaDeployedSet.patch")
file(COPY "${CMAKE_SOURCE_DIR}/librime-lua/"
     DESTINATION "${CMAKE_SOURCE_DIR}/librime/plugins/lua")

if(NOT EXISTS "${CMAKE_SOURCE_DIR}/librime/plugins/lua/thirdparty")
  file(COPY "${CMAKE_SOURCE_DIR}/librime-lua-deps/"
       DESTINATION "${CMAKE_SOURCE_DIR}/librime/plugins/lua/thirdparty")
endif()

option(BUILD_TEST "" OFF)
option(BUILD_STATIC "" ON)
option(ZIME_RIME_VERBOSE_TRACE "Trace every native dictionary lookup (slow)" OFF)
if(ZIME_RIME_VERBOSE_TRACE)
  add_compile_definitions(ZIME_RIME_VERBOSE_TRACE=1)
endif()
include("${CMAKE_CURRENT_LIST_DIR}/T9WorkCounters.cmake")
# Every ZIME change to librime; the same file as patches/zime-librime.patch, which Gradle applies first.
zime_apply_patch("${CMAKE_SOURCE_DIR}/librime" "${CMAKE_CURRENT_LIST_DIR}/RimeDictionary.patch")
add_subdirectory(librime)
include("${CMAKE_CURRENT_LIST_DIR}/ZimeRimeSources.cmake")
target_compile_options(
  rime-static PRIVATE "-ffile-prefix-map=${CMAKE_SOURCE_DIR}=." "-Wno-error=deprecated-declarations")

target_compile_options(
  rime-lua-objs PRIVATE "-ffile-prefix-map=${CMAKE_SOURCE_DIR}=.")
