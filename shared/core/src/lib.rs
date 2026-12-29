pub mod ai_prompt;
pub mod backup;
pub mod clipboard;
pub mod ffi;
pub mod sync_envelope;
pub mod typing_stats;

pub const CORE_VERSION: &str = env!("CARGO_PKG_VERSION");
mod voice_memory;
