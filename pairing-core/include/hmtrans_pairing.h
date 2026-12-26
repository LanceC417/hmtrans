#ifndef HMTRANS_PAIRING_H
#define HMTRANS_PAIRING_H
#include <stdint.h>
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
/* All buffers must be valid for the documented lengths. Return 0 on failure.
 * role: 0 initiator, 1 responder. code: exactly 6 ASCII digits.
 * context: UTF-8 length-prefixed session identity, 1..8192 bytes.
 * out_message: 33-byte SPAKE2 message; return value is a one-shot opaque handle.
 * finish consumes the handle even when validation fails; 32-byte out_key.
 */
uint32_t hm_pair_start(uint8_t role, const uint8_t *code, size_t code_len,
    const uint8_t *context, size_t context_len, uint8_t *out_message);
int32_t hm_pair_finish(uint32_t handle, const uint8_t *peer, size_t peer_len, uint8_t *out_key);
void hm_pair_abort(uint32_t handle);
#ifdef __cplusplus
}
#endif
#endif
