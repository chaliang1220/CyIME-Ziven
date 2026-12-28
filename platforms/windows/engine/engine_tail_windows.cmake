# Tail of the Windows engine build: replaces the Android JNI tail after include(Rime) and builds
# zime_rime.dll, a plain C-ABI DLL exposing the Rime C API (rime_get_api) to the TSF shell.
set(ONNXRUNTIME_DIR "${HOST_ORT_DIR}")
add_library(onnxruntime SHARED IMPORTED)
set_target_properties(onnxruntime PROPERTIES
  IMPORTED_LOCATION "${HOST_ORT_DIR}/onnxruntime.dll"
  IMPORTED_IMPLIB "${HOST_ORT_LIBRARY}"
  INTERFACE_INCLUDE_DIRECTORIES "${CMAKE_SOURCE_DIR}/onnxruntime/include")
target_link_libraries(rime-static "$<LINK_ONLY:onnxruntime>")
target_include_directories(rime-t9-objs PRIVATE "${CMAKE_SOURCE_DIR}/onnxruntime/include")

# MSVC linker: keep every object of the static Rime archive (module registration lives in static initializers).
add_library(rime_win SHARED "${HOST_ADAPTER_DIR}/rime_win_stub.cc" "${HOST_ADAPTER_DIR}/rime_win.def")
target_link_libraries(rime_win PRIVATE rime-static onnxruntime)
target_link_options(rime_win PRIVATE "LINKER:/WHOLEARCHIVE:$<TARGET_FILE:rime-static>")
set_target_properties(rime_win PROPERTIES
  OUTPUT_NAME "zime_rime" PREFIX ""
  RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib"
  LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")

# POSIX calls in the ZIME sources (localtime_r, S_ISDIR, two-argument mkdir, sigaction...): force-include the
# Windows compat header only into those targets; glog's own Windows port already defines localtime_r.
foreach(target rime-t9-objs rime_win)
  target_compile_options(${target} PRIVATE "SHELL:-include \"${HOST_ADAPTER_DIR}/win/posix_compat.h\"")
endforeach()
