#include "shim.h"
#include <string.h>

void cyime_rime_init_traits(RimeTraits *traits) {
    memset(traits, 0, sizeof(RimeTraits));
    traits->data_size = sizeof(RimeTraits) - sizeof(traits->data_size);
}

void cyime_rime_init_context(RimeContext *ctx) {
    memset(ctx, 0, sizeof(RimeContext));
    ctx->data_size = sizeof(RimeContext) - sizeof(ctx->data_size);
}

void cyime_rime_init_status(RimeStatus *status) {
    memset(status, 0, sizeof(RimeStatus));
    status->data_size = sizeof(RimeStatus) - sizeof(status->data_size);
}

void cyime_rime_init_commit(RimeCommit *commit) {
    memset(commit, 0, sizeof(RimeCommit));
    commit->data_size = sizeof(RimeCommit) - sizeof(commit->data_size);
}

RimeApi *cyime_rime_get_api(void) {
    return rime_get_api();
}
