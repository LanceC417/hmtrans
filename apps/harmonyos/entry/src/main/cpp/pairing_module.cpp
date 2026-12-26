#include <cstdint>
#include <cstring>
#include <napi/native_api.h>
#include "hmtrans_pairing.h"

namespace {
napi_value Fail(napi_env env) {
    napi_throw_error(env, nullptr, "安全配对消息无效或已失效");
    return nullptr;
}
napi_value PairingStart(napi_env env, napi_callback_info info) {
    size_t argc = 3;
    napi_value argv[3];
    if (napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr) != napi_ok || argc != 3)
        return Fail(env);
    uint32_t role = 0;
    void *code = nullptr, *context = nullptr, *message = nullptr;
    size_t codeLen = 0, contextLen = 0;
    if (napi_get_value_uint32(env, argv[0], &role) != napi_ok || role > 1 ||
        napi_get_arraybuffer_info(env, argv[1], &code, &codeLen) != napi_ok || codeLen != 6 ||
        napi_get_arraybuffer_info(env, argv[2], &context, &contextLen) != napi_ok ||
        contextLen == 0 || contextLen > 8192) return Fail(env);
    napi_value result, out, handleValue;
    if (napi_create_object(env, &result) != napi_ok ||
        napi_create_arraybuffer(env, 33, &message, &out) != napi_ok) return Fail(env);
    uint32_t handle = hm_pair_start(static_cast<uint8_t>(role), static_cast<uint8_t *>(code), codeLen,
        static_cast<uint8_t *>(context), contextLen, static_cast<uint8_t *>(message));
    if (!handle) return Fail(env);
    if (napi_create_uint32(env, handle, &handleValue) != napi_ok ||
        napi_set_named_property(env, result, "handle", handleValue) != napi_ok ||
        napi_set_named_property(env, result, "message", out) != napi_ok) {
        hm_pair_abort(handle); return Fail(env);
    }
    return result;
}
napi_value PairingFinish(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value argv[2], out;
    uint32_t handle = 0;
    void *peer = nullptr, *key = nullptr;
    size_t peerLen = 0;
    if (napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr) != napi_ok || argc != 2 ||
        napi_get_value_uint32(env, argv[0], &handle) != napi_ok || handle == 0)
        return Fail(env);
    if (napi_get_arraybuffer_info(env, argv[1], &peer, &peerLen) != napi_ok ||
        peerLen != 33 || napi_create_arraybuffer(env, 32, &key, &out) != napi_ok) {
        hm_pair_abort(handle); return Fail(env);
    }
    if (!hm_pair_finish(handle, static_cast<uint8_t *>(peer), peerLen, static_cast<uint8_t *>(key)))
        return Fail(env);
    return out;
}
napi_value PairingAbort(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1], result;
    uint32_t handle = 0;
    if (napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr) == napi_ok && argc == 1 &&
        napi_get_value_uint32(env, argv[0], &handle) == napi_ok) hm_pair_abort(handle);
    napi_get_undefined(env, &result);
    return result;
}
napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor properties[] = {
        {"pairingStart", nullptr, PairingStart, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"pairingFinish", nullptr, PairingFinish, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"pairingAbort", nullptr, PairingAbort, nullptr, nullptr, nullptr, napi_default, nullptr},
    };
    napi_define_properties(env, exports, sizeof(properties) / sizeof(properties[0]), properties);
    return exports;
}
}
static napi_module module = {
    .nm_version = 1, .nm_flags = 0, .nm_filename = nullptr, .nm_register_func = Init,
    .nm_modname = "hmtrans_pairing", .nm_priv = nullptr, .reserved = {nullptr},
};
extern "C" __attribute__((constructor)) void RegisterHMTransPairing() { napi_module_register(&module); }
