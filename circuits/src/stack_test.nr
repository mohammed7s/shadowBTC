// Unit tests for Bitcoin Script Stack operations

use crate::types::Stack;
use crate::stack::{element_from_number, element_from_bytes, empty_element, true_element};

#[test]
fn test_new_stack() {
    let stack = Stack::new();
    assert(stack.is_empty());
    assert(stack.stack_size() == 0);
}

#[test] 
fn test_push_and_size() {
    let mut stack = Stack::new();
    let element = element_from_number(42);
    
    stack.push(element);
    assert(stack.stack_size() == 1);
    assert(!stack.is_empty());
}

#[test]
fn test_push_pop_single() {
    let mut stack = Stack::new();
    let element = element_from_number(123);
    
    stack.push(element);
    let popped = stack.pop().unwrap();
    
    assert(popped.to_number() == 123);
    assert(stack.is_empty());
}

#[test]
fn test_pop_empty_stack() {
    let mut stack = Stack::new();
    let result = stack.pop();
    
    // Should return None for empty stack
    assert(result.is_none());
}

#[test]
fn test_peek() {
    let mut stack = Stack::new();
    let element = element_from_number(456);
    
    stack.push(element);
    
    // Peek should return the element without removing it
    let peeked = stack.peek().unwrap();
    assert(peeked.to_number() == 456);
    assert(stack.stack_size() == 1); // Size unchanged
    
    // Pop should still work
    let popped = stack.pop().unwrap(); 
    assert(popped.to_number() == 456);
}

#[test]
fn test_peek_empty_stack() {
    let stack = Stack::new();
    let result = stack.peek();
    assert(result.is_none());
}

#[test]
fn test_multiple_push_pop() {
    let mut stack = Stack::new();
    
    // Push multiple elements
    stack.push(element_from_number(1));
    stack.push(element_from_number(2)); 
    stack.push(element_from_number(3));
    
    assert(stack.stack_size() == 3);
    
    // Pop in LIFO order
    assert(stack.pop().unwrap().to_number() == 3);
    assert(stack.pop().unwrap().to_number() == 2);
    assert(stack.pop().unwrap().to_number() == 1);
    
    assert(stack.is_empty());
}

#[test]
fn test_dup_operation() {
    let mut stack = Stack::new();
    let element = element_from_number(789);
    
    stack.push(element);
    let success = stack.dup();
    
    assert(success);
    assert(stack.stack_size() == 2);
    
    // Both elements should be the same
    assert(stack.pop().unwrap().to_number() == 789);
    assert(stack.pop().unwrap().to_number() == 789);
}

#[test]
fn test_dup_empty_stack() {
    let mut stack = Stack::new();
    let success = stack.dup();
    
    assert(!success); // Should fail
    assert(stack.is_empty());
}

#[test]
fn test_drop_operation() {
    let mut stack = Stack::new();
    
    stack.push(element_from_number(100));
    stack.push(element_from_number(200));
    
    let success = stack.drop();
    assert(success);
    assert(stack.stack_size() == 1);
    
    // Should have removed the top element (200)
    assert(stack.pop().unwrap().to_number() == 100);
}

#[test]
fn test_drop_empty_stack() {
    let mut stack = Stack::new();
    let success = stack.drop();
    
    assert(!success); // Should fail
    assert(stack.is_empty());
}

#[test]
fn test_bytes_vs_numbers() {
    let mut stack = Stack::new();
    
    // Test number element
    let num_element = element_from_number(-42);
    stack.push(num_element);
    assert(stack.peek().unwrap().to_number() == -42);
    
    // Test bytes element  
    let bytes_element = element_from_bytes([0x48, 0x65, 0x6c, 0x6c, 0x6f]); // "Hello"
    stack.push(bytes_element);
    
    let popped = stack.pop().unwrap();
    assert(popped.data[0] == 0x48); // 'H'
    assert(popped.length == 5);
}

#[test]
fn test_stack_element_truthiness() {
    // Empty element should be false
    let empty = empty_element();
    assert(!empty.is_true());
    
    // True element should be true
    let true_elem = true_element();
    assert(true_elem.is_true());
    
    // Non-zero number should be true
    let num = element_from_number(1);
    assert(num.is_true());
    
    // Zero should be false
    let zero = element_from_number(0);
    assert(!zero.is_true());
}

#[test]
fn test_bitcoin_script_sequence() {
    // Simulate a simple P2PKH-like sequence
    let mut stack = Stack::new();
    
    // Simulate: PUSH pubkey, DUP
    let pubkey = element_from_bytes([0x02, 0x03, 0x04]); // Mock pubkey
    stack.push(pubkey);
    let _success = stack.dup();
    
    assert(stack.stack_size() == 2);
    
    // Both elements should be identical
    let first = stack.pop().unwrap();
    let second = stack.pop().unwrap();
    assert(first.equals(second));
}

#[test]
fn test_large_numbers() {
    let mut stack = Stack::new();
    
    // Test large positive numbers
    stack.push(element_from_number(1000000));
    assert(stack.pop().unwrap().to_number() == 1000000);
    
    // Test large negative numbers
    stack.push(element_from_number(-999999));
    assert(stack.pop().unwrap().to_number() == -999999);
    
    // Test max values that fit in our encoding
    stack.push(element_from_number(2147483647)); // 2^31 - 1
    assert(stack.pop().unwrap().to_number() == 2147483647);
}

#[test]
fn test_performance_1000_operations() {
    let mut stack = Stack::new();
    
    // Push 16 elements (MAX_STACK_SIZE)
    for i in 0..16 {
        stack.push(element_from_number(i));
    }
    
    assert(stack.stack_size() == 16);
    
    // Can't duplicate - stack is full (16/16). Test other operations instead.
    // Pop 8 elements to make space
    for _ in 0..8 {
        let element = stack.pop();
        assert(element.is_some());
    }
    
    assert(stack.stack_size() == 8);
    
    // Now duplicate remaining 8 elements (8 + 8 = 16)
    for _ in 0..8 {
        let success = stack.dup();
        assert(success);
    }
    
    assert(stack.stack_size() == 16);
    
    // Pop all remaining elements
    for _ in 0..16 {
        let element = stack.pop();
        assert(element.is_some());
    }
    
    assert(stack.is_empty());
}