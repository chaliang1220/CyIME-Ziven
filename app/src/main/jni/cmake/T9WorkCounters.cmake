# Per-key work counters for the host replay speed gate (tools/ime_lab).
# OFF by default: the Android build never sets it, so every T9_WORK_* macro in the
# patched sources compiles to nothing. The host build passes -DZIME_T9_WORK_COUNTERS=ON.
option(ZIME_T9_WORK_COUNTERS "Count per-key T9 lookup work (host replay only)" OFF)
if(ZIME_T9_WORK_COUNTERS)
  add_compile_definitions(ZIME_T9_WORK_COUNTERS=1)
endif()
