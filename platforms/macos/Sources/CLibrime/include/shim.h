#ifndef ZIME_LIBRIME_SHIM_H
#define ZIME_LIBRIME_SHIM_H

#include "rime_api.h"
#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Helper functions to avoid Swift C-macro expansion issues with RIME_STRUCT_INIT
void zime_rime_init_traits(RimeTraits *traits);
void zime_rime_init_context(RimeContext *ctx);
void zime_rime_init_status(RimeStatus *status);
void zime_rime_init_commit(RimeCommit *commit);
RimeApi *zime_rime_get_api(void);

#ifdef __cplusplus
}
#endif

#endif
