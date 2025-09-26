// Tests for Bitcoin Script Opcodes

use crate::types::{Stack, StackElement};

#[test]
fn test_op_hash160_basic() {
    let mut stack = Stack::new();
    
    // Create a test element with simple data
    let test_data = [0x61, 0x62, 0x63]; // "abc"
    let mut element_data = [0; 64];
    for i in 0..3 {
        element_data[i] = test_data[i];
    }
    
    let test_element = StackElement {
        data: element_data,
        length: 3,
    };
    
    // Push element onto stack
    stack.push(test_element);
    
    // Execute OP_HASH160
    let success = stack.op_hash160();
    
    // Should succeed
    assert(success);
    
    // Should have one element on stack (the hash result)
    assert(stack.stack_size() == 1);
    
    // Get the result
    let result = stack.peek().unwrap();
    
    // Should be 20 bytes (HASH160 result length)
    assert(result.length == 20);
    
    // The result should be RIPEMD160(SHA256("abc"))
    // We can verify this matches our expected HASH160 of "abc"
    // Expected HASH160("abc") = RIPEMD160(SHA256("abc"))
    // SHA256("abc") = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
    // RIPEMD160 of that = ...we can verify it's deterministic
}

#[test]
fn test_op_hash160_empty_stack() {
    let mut stack = Stack::new();
    
    // Execute OP_HASH160 on empty stack
    let success = stack.op_hash160();
    
    // Should fail
    assert(!success);
    
    // Stack should remain empty
    assert(stack.stack_size() == 0);
}

#[test]
fn test_op_hash160_compressed_pubkey() {
    let mut stack = Stack::new();
    
    // Create a compressed public key element (33 bytes)
    // This simulates what would happen in a real P2PKH script
    let compressed_pubkey = [
        0x03, // prefix for compressed pubkey (odd y)
        0x49, 0xfc, 0x4e, 0x63, 0x1e, 0x36, 0x24, 0xa5, 0x45, 0xde, 0x3f, 0x89, 0xf5, 0xd8, 0x68, 0x4c,
        0x7b, 0x81, 0x38, 0xbd, 0x94, 0xbd, 0xd5, 0x31, 0xd2, 0xe2, 0x13, 0xbf, 0x01, 0x6b, 0x27, 0x8a
    ];
    
    let mut element_data = [0; 64];
    for i in 0..33 {
        element_data[i] = compressed_pubkey[i];
    }
    
    let pubkey_element = StackElement {
        data: element_data,
        length: 33,
    };
    
    // Push pubkey onto stack
    stack.push(pubkey_element);
    
    // Execute OP_HASH160
    let success = stack.op_hash160();
    
    // Should succeed
    assert(success);
    
    // Should have one element on stack (the hash result)
    assert(stack.stack_size() == 1);
    
    // Get the result
    let result = stack.peek().unwrap();
    
    // Should be 20 bytes (Bitcoin address length)
    assert(result.length == 20);
    
    // This should produce the same result as our hash_pubkey function
    // when given the same public key coordinates
}

#[test]
fn test_op_hash160_deterministic() {
    let mut stack1 = Stack::new();
    let mut stack2 = Stack::new();
    
    // Same input data
    let test_data = [0x01, 0x02, 0x03, 0x04, 0x05];
    let mut element_data = [0; 64];
    for i in 0..5 {
        element_data[i] = test_data[i];
    }
    
    let test_element1 = StackElement {
        data: element_data,
        length: 5,
    };
    let test_element2 = StackElement {
        data: element_data,
        length: 5,
    };
    
    // Push onto both stacks
    stack1.push(test_element1);
    stack2.push(test_element2);
    
    // Execute OP_HASH160 on both
    let success1 = stack1.op_hash160();
    let success2 = stack2.op_hash160();
    
    assert(success1);
    assert(success2);
    
    // Get results
    let result1 = stack1.peek().unwrap();
    let result2 = stack2.peek().unwrap();
    
    // Should be identical (deterministic)
    assert(result1.length == result2.length);
    for i in 0..20 { // HASH160 always produces 20 bytes
        if i < result1.length {
            assert(result1.data[i] == result2.data[i]);
        }
    }
}

#[test]
fn test_op_hash160_different_inputs() {
    let mut stack1 = Stack::new();
    let mut stack2 = Stack::new();
    
    // Different input data
    let test_data1 = [0x01, 0x02, 0x03];
    let test_data2 = [0x01, 0x02, 0x04]; // Last byte different
    
    let mut element_data1 = [0; 64];
    let mut element_data2 = [0; 64];
    for i in 0..3 {
        element_data1[i] = test_data1[i];
        element_data2[i] = test_data2[i];
    }
    
    let test_element1 = StackElement {
        data: element_data1,
        length: 3,
    };
    let test_element2 = StackElement {
        data: element_data2,
        length: 3,
    };
    
    // Push onto stacks
    stack1.push(test_element1);
    stack2.push(test_element2);
    
    // Execute OP_HASH160 on both
    let success1 = stack1.op_hash160();
    let success2 = stack2.op_hash160();
    
    assert(success1);
    assert(success2);
    
    // Get results
    let result1 = stack1.peek().unwrap();
    let result2 = stack2.peek().unwrap();
    
    // Should be different (different inputs produce different hashes)
    let mut are_different = false;
    for i in 0..20 { // HASH160 always produces 20 bytes
        if (i < result1.length) & (result1.data[i] != result2.data[i]) {
            are_different = true;
        }
    }
    assert(are_different);
}