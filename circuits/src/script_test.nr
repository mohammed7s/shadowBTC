// Tests for Bitcoin Script execution engine

use crate::types::{Stack, StackElement};
use crate::script::execute_script;

#[test]
fn test_simple_script_execution() {
    let stack = Stack::new();
    
    // Create minimal script: just push 1 byte
    let mut script = [0; 100]; // Use MAX_SCRIPT_SIZE
    script[0] = 1;     // Push 1 byte
    script[1] = 0xFF;  // The byte to push
    
    // Execute the script with dummy tx hash
    let tx_hash = [0; 32];
    let success = execute_script(script, 2, stack, tx_hash);
    
    // Should succeed - we have one non-zero element on stack
    assert(success);
}

#[test]
fn test_script_with_opcodes() {
    let stack = Stack::new();
    
    // Create script: Push 1 byte, DUP, DROP
    // Result should be one element on stack
    let mut script = [0; 100];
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
    let tx_hash = [0; 32];
    let success = execute_script(script, pos as u32, stack, tx_hash);
    
    // Should succeed - we have one non-zero element
    assert(success);
}

#[test]
fn test_empty_script() {
    let stack = Stack::new();
    let script = [0; 100];
    
    // Execute empty script
    let tx_hash = [0; 32];
    let success = execute_script(script, 0, stack, tx_hash);
    
    // Should fail - empty stack doesn't have exactly one true element
    assert(!success);
}

#[test]
fn test_script_failure_case() {
    let stack = Stack::new();
    
    // Create script that pushes two elements - should fail final check
    let mut script = [0; 100];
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
    let tx_hash = [0; 32];
    let success = execute_script(script, pos as u32, stack, tx_hash);
    
    // Should fail - we need exactly 1 element, not 2
    assert(!success);
}

#[test]
fn test_checksig_real_bitcoin_data() {
    let mut stack = Stack::new();
    
    // REAL Bitcoin transaction from Programming Bitcoin (tx: 0100000001813f79011acb80925dfe...)
    // Public key coordinates extracted from compressed pubkey 0349fc4e631e3624a545de3f89f5d8684c7b8138bd94bdd531d2e213bf016b278a
    let pubkey_x = [
        0x49, 0xfc, 0x4e, 0x63, 0x1e, 0x36, 0x24, 0xa5, 0x45, 0xde, 0x3f, 0x89, 0xf5, 0xd8, 0x68, 0x4c,
        0x7b, 0x81, 0x38, 0xbd, 0x94, 0xbd, 0xd5, 0x31, 0xd2, 0xe2, 0x13, 0xbf, 0x01, 0x6b, 0x27, 0x8a
    ];
    let pubkey_y = [
        0xa5, 0x6c, 0x89, 0x64, 0x89, 0xc7, 0x1d, 0xfc, 0x65, 0x70, 0x1c, 0xe2, 0x50, 0x50, 0xf5, 0x42,
        0xf3, 0x36, 0x89, 0x3f, 0xb8, 0xcd, 0x15, 0xf4, 0xe8, 0xe5, 0xc1, 0x24, 0xdb, 0xf5, 0x8e, 0x47
    ];
    
    // Real message hash from Bitcoin test vector (signature hash)
    let tx_hash = [
        0x27, 0xe0, 0xc5, 0x99, 0x4d, 0xec, 0x78, 0x24, 0xe5, 0x6d, 0xec, 0x6b, 0x2f, 0xcb, 0x34, 0x2e,
        0xb7, 0xcd, 0xb0, 0xd0, 0x95, 0x7c, 0x2f, 0xce, 0x98, 0x82, 0xf7, 0x15, 0xe8, 0x5d, 0x81, 0xa6
    ];
    
    // Real signature (r, s) extracted from DER encoding 3045022100ed81ff192e75a3fd2304004dcadb746fa5e24c5031ccfcf21320b0277457c98f02207a986d955c6e0cb35d446a89d3f56100f4d7f67801c31967743a9c8e10615bed
    let sig_r = [
        0xed, 0x81, 0xff, 0x19, 0x2e, 0x75, 0xa3, 0xfd, 0x23, 0x04, 0x00, 0x4d, 0xca, 0xdb, 0x74, 0x6f,
        0xa5, 0xe2, 0x4c, 0x50, 0x31, 0xcc, 0xfc, 0xf2, 0x13, 0x20, 0xb0, 0x27, 0x74, 0x57, 0xc9, 0x8f
    ];
    let sig_s = [
        0x7a, 0x98, 0x6d, 0x95, 0x5c, 0x6e, 0x0c, 0xb3, 0x5d, 0x44, 0x6a, 0x89, 0xd3, 0xf5, 0x61, 0x00,
        0xf4, 0xd7, 0xf6, 0x78, 0x01, 0xc3, 0x19, 0x67, 0x74, 0x3a, 0x9c, 0x8e, 0x10, 0x61, 0x5b, 0xed
    ];
    
    // Create signature element (64 bytes: r + s) - FULL SIZE NOW!
    let mut sig_data = [0; 64]; // Full MAX_ELEMENT_SIZE 
    for i in 0..32 {
        sig_data[i] = sig_r[i];
    }
    for i in 0..32 { // Full 32 bytes of s now fits!
        sig_data[32 + i] = sig_s[i];
    }
    let sig_element = StackElement {
        data: sig_data,
        length: 64,
    };
    
    // Create pubkey element (64 bytes: x + y) - FULL SIZE NOW!
    let mut pubkey_data = [0; 64]; // Full MAX_ELEMENT_SIZE
    for i in 0..32 {
        pubkey_data[i] = pubkey_x[i];
    }
    for i in 0..32 { // Full 32 bytes of y now fits!
        pubkey_data[32 + i] = pubkey_y[i];
    }
    let pubkey_element = StackElement {
        data: pubkey_data,
        length: 64,
    };
    
    // Push signature and pubkey onto stack
    stack.push(sig_element);
    stack.push(pubkey_element);
    
    // Call OP_CHECKSIG 
    let success = stack.op_checksig(tx_hash);
    
    // Should execute successfully 
    assert(success);
    
    // Should have exactly one element on stack
    assert(stack.stack_size() == 1);
    
    // NOW LET'S CHECK IF THE SIGNATURE ACTUALLY VERIFIED!
    let result_element = stack.peek().unwrap();
    let signature_is_valid = result_element.is_true();
    
    // NOW TEST REAL BITCOIN SIGNATURE VERIFICATION!
    // This should succeed with properly extracted Bitcoin data
    assert(signature_is_valid); // Real Bitcoin signature should verify!
}

#[test]
fn test_checksig_with_fake_data() {
    let mut stack = Stack::new();
    
    // Use working data from Prover.toml (should pass verification)
    let tx_hash = [
        0xdd, 0x3a, 0x1f, 0xe3, 0xa7, 0x84, 0xb9, 0x32, 0x9b, 0x6f, 0x4d, 0xd1, 0x92, 0x41, 0xa3, 0x3e, 
        0x82, 0xb3, 0xe6, 0xfb, 0x7d, 0x4f, 0x52, 0x02, 0x8d, 0xa6, 0x3d, 0x5f, 0x12, 0x35, 0xf4, 0x8f
    ];
    
    // Real signature from Prover.toml
    let sig_r = [
        0xf2, 0x82, 0xd0, 0xc9, 0xc8, 0xa8, 0x51, 0x8a, 0x41, 0x23, 0x6b, 0xa2, 0xe8, 0x94, 0xb9, 0x46, 
        0x69, 0xc1, 0x5b, 0x1f, 0x1e, 0x06, 0xe4, 0xf9, 0xf2, 0xff, 0x3f, 0x35, 0xa1, 0x95, 0xa0, 0x4a
    ];
    let sig_s = [
        0x0c, 0x3e, 0xb1, 0xbb, 0x55, 0x39, 0x5c, 0xd8, 0x44, 0xb6, 0x08, 0x6d, 0x83, 0x53, 0x0f, 0x16, 
        0x8e, 0xcc, 0x98, 0x4a, 0xb5, 0x15, 0x62, 0x17, 0xc3, 0xd2, 0x8e, 0x5f, 0x5f, 0xa6, 0x16, 0x9d
    ];
    
    let pubkey_x = [
        0xb0, 0xcc, 0x78, 0x50, 0x6c, 0x0a, 0xf4, 0xec, 0x81, 0xab, 0xde, 0xee, 0x2e, 0xd5, 0xfc, 0x08, 
        0x54, 0xdc, 0xbe, 0xc3, 0xa9, 0xd1, 0xdc, 0xce, 0xbf, 0x77, 0xfb, 0x89, 0xe8, 0xee, 0xea, 0x3c
    ];
    let pubkey_y = [
        0x1e, 0xf3, 0xb4, 0x03, 0x09, 0x34, 0x57, 0x19, 0xdf, 0xf1, 0x75, 0x4d, 0xab, 0x42, 0x5b, 0x11, 
        0xab, 0x5b, 0x00, 0x11, 0x3a, 0x67, 0x03, 0xca, 0x84, 0x77, 0x95, 0x19, 0xe8, 0xc7, 0xcc, 0xc4
    ];
    
    // Create signature element (64 bytes: r + s)
    let mut sig_data = [0; 64];
    for i in 0..32 {
        sig_data[i] = sig_r[i];
        sig_data[32 + i] = sig_s[i];
    }
    let sig_element = StackElement {
        data: sig_data,
        length: 64,
    };
    
    // Create pubkey element (64 bytes: x + y)
    let mut pubkey_data = [0; 64];
    for i in 0..32 {
        pubkey_data[i] = pubkey_x[i];
        pubkey_data[32 + i] = pubkey_y[i];
    }
    let pubkey_element = StackElement {
        data: pubkey_data,
        length: 64,
    };
    
    // Push signature and pubkey onto stack
    stack.push(sig_element);
    stack.push(pubkey_element);
    
    // Call OP_CHECKSIG 
    let success = stack.op_checksig(tx_hash);
    
    // Should execute successfully with valid signature data
    assert(success);
    
    // Should have exactly one element on stack
    assert(stack.stack_size() == 1);
    
    // Valid signature should verify as true
    let signature_is_valid = stack.peek().unwrap().is_true();
    assert(signature_is_valid);
}

#[test]
fn test_checksig_invalid_signature_fails() {
    let mut stack = Stack::new();
    
    // Use working data from Prover.toml but corrupt ONE byte of signature 
    let sig_r = [
        0xf2, 0x82, 0xd0, 0xc9, 0xc8, 0xa8, 0x51, 0x8a, 0x41, 0x23, 0x6b, 0xa2, 0xe8, 0x94, 0xb9, 0x46, 
        0x69, 0xc1, 0x5b, 0x1f, 0x1e, 0x06, 0xe4, 0xf9, 0xf2, 0xff, 0x3f, 0x35, 0xa1, 0x95, 0xa0, 0x00  // Changed last byte from 0x4a to 0x00
    ];
    let sig_s = [
        0x0c, 0x3e, 0xb1, 0xbb, 0x55, 0x39, 0x5c, 0xd8, 0x44, 0xb6, 0x08, 0x6d, 0x83, 0x53, 0x0f, 0x16, 
        0x8e, 0xcc, 0x98, 0x4a, 0xb5, 0x15, 0x62, 0x17, 0xc3, 0xd2, 0x8e, 0x5f, 0x5f, 0xa6, 0x16, 0x9d
    ];
    let pubkey_x = [
        0xb0, 0xcc, 0x78, 0x50, 0x6c, 0x0a, 0xf4, 0xec, 0x81, 0xab, 0xde, 0xee, 0x2e, 0xd5, 0xfc, 0x08, 
        0x54, 0xdc, 0xbe, 0xc3, 0xa9, 0xd1, 0xdc, 0xce, 0xbf, 0x77, 0xfb, 0x89, 0xe8, 0xee, 0xea, 0x3c
    ];
    let pubkey_y = [
        0x1e, 0xf3, 0xb4, 0x03, 0x09, 0x34, 0x57, 0x19, 0xdf, 0xf1, 0x75, 0x4d, 0xab, 0x42, 0x5b, 0x11, 
        0xab, 0x5b, 0x00, 0x11, 0x3a, 0x67, 0x03, 0xca, 0x84, 0x77, 0x95, 0x19, 0xe8, 0xc7, 0xcc, 0xc4
    ];
    let tx_hash = [
        0xdd, 0x3a, 0x1f, 0xe3, 0xa7, 0x84, 0xb9, 0x32, 0x9b, 0x6f, 0x4d, 0xd1, 0x92, 0x41, 0xa3, 0x3e, 
        0x82, 0xb3, 0xe6, 0xfb, 0x7d, 0x4f, 0x52, 0x02, 0x8d, 0xa6, 0x3d, 0x5f, 0x12, 0x35, 0xf4, 0x8f
    ];
    
    // Create elements
    let mut sig_data = [0; 64];
    for i in 0..32 {
        sig_data[i] = sig_r[i];
        sig_data[32 + i] = sig_s[i];
    }
    let mut pubkey_data = [0; 64];
    for i in 0..32 {
        pubkey_data[i] = pubkey_x[i];
        pubkey_data[32 + i] = pubkey_y[i];
    }
    
    stack.push(StackElement { data: sig_data, length: 64 });
    stack.push(StackElement { data: pubkey_data, length: 64 });
    
    let success = stack.op_checksig(tx_hash);
    assert(success);
    assert(stack.stack_size() == 1);
    
    // Corrupted signature should NOT verify
    let signature_is_valid = stack.peek().unwrap().is_true();
    assert(!signature_is_valid); // Should fail with corrupted signature
}