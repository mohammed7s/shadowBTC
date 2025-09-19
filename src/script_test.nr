// Tests for Bitcoin Script execution engine

use crate::types::Stack;
use crate::script::execute_script;

#[test]
fn test_simple_script_execution() {
    let stack = Stack::new();
    
    // Create minimal script: just push 1 byte
    let mut script = [0; 50]; // Use MAX_SCRIPT_SIZE
    script[0] = 1;     // Push 1 byte
    script[1] = 0xFF;  // The byte to push
    
    // Execute the script
    let success = execute_script(script, 2, stack);
    
    // Should succeed - we have one non-zero element on stack
    assert(success);
}

#[test]
fn test_script_with_opcodes() {
    let stack = Stack::new();
    
    // Create script: Push 1 byte, DUP, DROP
    // Result should be one element on stack
    let mut script = [0; 50];
    let mut pos = 0;
    
    // Push 1 byte: [0x42]
    script[pos] = 1;      // Push 1 byte
    script[pos + 1] = 0x42; // The byte
    pos += 2;
    
    // DUP (opcode 76)
    script[pos] = 76;     // dup
    pos += 1;
    
    // DROP (opcode 78) 
    script[pos] = 78;     // drop
    pos += 1;
    
    // Execute: Push 0x42, DUP (now [0x42, 0x42]), DROP (now [0x42])
    let success = execute_script(script, pos as u32, stack);
    
    // Should succeed - we have one non-zero element
    assert(success);
}

#[test]
fn test_empty_script() {
    let stack = Stack::new();
    let script = [0; 50];
    
    // Execute empty script
    let success = execute_script(script, 0, stack);
    
    // Should fail - empty stack doesn't have exactly one true element
    assert(!success);
}

#[test]
fn test_script_failure_case() {
    let stack = Stack::new();
    
    // Create script that pushes two elements - should fail final check
    let mut script = [0; 50];
    let mut pos = 0;
    
    // Push first byte
    script[pos] = 1;
    script[pos + 1] = 0x42;
    pos += 2;
    
    // Push second byte  
    script[pos] = 1;
    script[pos + 1] = 0x43;
    pos += 2;
    
    // Execute - will have 2 elements on stack
    let success = execute_script(script, pos as u32, stack);
    
    // Should fail - we need exactly 1 element, not 2
    assert(!success);
}