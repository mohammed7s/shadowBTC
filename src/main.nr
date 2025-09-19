// Bitcoin Script ZK Verification Library
// Main entry point

mod types;
mod stack;
mod opcodes;
mod script;

mod stack_test;
mod script_test;

// Test script execution with medium arrays (2.5x from small)
fn main(script_data: [u8; 25], script_len: u32) -> pub bool {
    let stack = types::Stack::new();
    
    let mut medium_script = [0; 50];
    for i in 0..25 {
        medium_script[i] = script_data[i];
    }
    
    script::execute_script(medium_script, script_len, stack)
}