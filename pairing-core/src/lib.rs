//! Shared password-authenticated pairing adapter. No home-grown group arithmetic.
//! RustCrypto SPAKE2 0.4.0; explicit key confirmation is performed by the transport.
use spake2::{Ed25519Group, Identity, Password, Spake2};
use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};
use zeroize::Zeroize;

const MESSAGE_SIZE: usize = 33;
const KEY_SIZE: usize = 32;
const MAX_SESSIONS: usize = 32;
type Session = Spake2<Ed25519Group>;
#[derive(Default)]
struct Sessions {
    next: u32,
    active: HashMap<u32, Session>,
}
static SESSIONS: OnceLock<Mutex<Sessions>> = OnceLock::new();
fn sessions() -> &'static Mutex<Sessions> { SESSIONS.get_or_init(|| Mutex::new(Sessions::default())) }

fn begin(role: u8, code: &[u8], context: &[u8]) -> Option<(Session, Vec<u8>)> {
    if code.len() != 6 || !code.iter().all(u8::is_ascii_digit) ||
        context.is_empty() || context.len() > 8192 { return None; }
    let password = Password::new(code);
    let mut ia = b"HMTrans|PAKE-v2|initiator|".to_vec();
    ia.extend_from_slice(context);
    let mut ib = b"HMTrans|PAKE-v2|responder|".to_vec();
    ib.extend_from_slice(context);
    let a = Identity::new(&ia);
    let b = Identity::new(&ib);
    match role {
        0 => Some(Session::start_a(&password, &a, &b)),
        1 => Some(Session::start_b(&password, &a, &b)),
        _ => None,
    }
}

#[no_mangle]
pub unsafe extern "C" fn hm_pair_start(role: u8, code: *const u8, code_len: usize,
    context: *const u8, context_len: usize, out_message: *mut u8) -> u32 {
    if code.is_null() || context.is_null() || out_message.is_null()
        || code_len != 6 || context_len == 0 || context_len > 8192 { return 0; }
    let Ok(mut registry) = sessions().lock() else { return 0; };
    if registry.active.len() >= MAX_SESSIONS { return 0; }
    let Some((state, message)) = begin(role, std::slice::from_raw_parts(code, code_len),
        std::slice::from_raw_parts(context, context_len)) else { return 0; };
    if message.len() != MESSAGE_SIZE { return 0; }
    let handle = loop {
        registry.next = registry.next.wrapping_add(1);
        if registry.next != 0 && !registry.active.contains_key(&registry.next) { break registry.next; }
    };
    registry.active.insert(handle, state);
    std::ptr::copy_nonoverlapping(message.as_ptr(), out_message, MESSAGE_SIZE);
    handle
}

#[no_mangle]
pub unsafe extern "C" fn hm_pair_finish(handle: u32, peer: *const u8,
    peer_len: usize, out_key: *mut u8) -> i32 {
    let state = match sessions().lock() {
        Ok(mut registry) => registry.active.remove(&handle),
        Err(_) => None,
    };
    let Some(state) = state else { return 0; };
    if peer.is_null() || out_key.is_null() || peer_len != MESSAGE_SIZE { return 0; }
    let Ok(mut key) = state.finish(std::slice::from_raw_parts(peer, peer_len)) else { return 0; };
    if key.len() != KEY_SIZE { key.zeroize(); return 0; }
    std::ptr::copy_nonoverlapping(key.as_ptr(), out_key, KEY_SIZE);
    key.zeroize();
    1
}

#[no_mangle]
pub extern "C" fn hm_pair_abort(handle: u32) {
    if let Ok(mut registry) = sessions().lock() { registry.active.remove(&handle); }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn exchange(a: &[u8], b: &[u8], ca: &[u8], cb: &[u8]) -> (Vec<u8>, Vec<u8>) {
        let (sa, ma) = begin(0, a, ca).unwrap();
        let (sb, mb) = begin(1, b, cb).unwrap();
        (sa.finish(&mb).unwrap(), sb.finish(&ma).unwrap())
    }
    #[test]
    fn equal_code_and_context_agree() {
        let (a,b) = exchange(b"123456", b"123456", b"synthetic", b"synthetic");
        assert_eq!(a,b); assert_eq!(a.len(),32);
    }
    #[test]
    fn different_code_or_identity_disagrees() {
        let (a,b) = exchange(b"123456", b"654321", b"synthetic", b"synthetic");
        assert_ne!(a,b);
        let (a,b) = exchange(b"123456", b"123456", b"synthetic", b"other");
        assert_ne!(a,b);
    }
    #[test]
    fn malformed_inputs_and_one_shot_handles() {
        assert!(begin(0,b"12345x",b"ctx").is_none());
        let mut msg = [0u8; MESSAGE_SIZE];
        let id = unsafe { hm_pair_start(0,b"123456".as_ptr(),6,b"ctx".as_ptr(),3,msg.as_mut_ptr()) };
        assert_ne!(id,0);
        let mut out=[0u8;KEY_SIZE];
        assert_eq!(unsafe{hm_pair_finish(id,msg.as_ptr(),2,out.as_mut_ptr())},0);
        assert_eq!(unsafe{hm_pair_finish(id,msg.as_ptr(),MESSAGE_SIZE,out.as_mut_ptr())},0);
        hm_pair_abort(id);
    }
}
