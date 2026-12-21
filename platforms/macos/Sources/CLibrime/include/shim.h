#ifndef CYIME_LIBRIME_SHIM_H
#define CYIME_LIBRIME_SHIM_H

#include "rime_api.h"
#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Helper functions to avoid Swift C-macro expansion issues with RIME_STRUCT_INIT
void cyime_rime_init_traits(RimeTraits *traits);
void cyime_rime_init_context(RimeContext *ctx);
void cyime_rime_init_status(RimeStatus *status);
void cyime_rime_init_commit(RimeCommit *commit);
RimeApi *cyime_rime_get_api(void);

#ifdef __cplusplus
}
#endif

#endif
