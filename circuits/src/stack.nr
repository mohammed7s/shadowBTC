// Bitcoin Script Stack Operations - Essential operations only for POC

use crate::types::{Stack, StackElement, MAX_STACK_SIZE};

impl Stack {
    // Essential stack operations for P2PKH/P2SH POC
    
    // Push element onto the stack
    pub fn push(&mut self, element: StackElement) {
        if self.elements_len < MAX_STACK_SIZE {
            self.elements[self.elements_len] = element;
            self.elements_len += 1;
        }
    }

    // Pop element from the stack (returns None if empty)
    pub fn pop(&mut self) -> Option<StackElement> {
        if self.elements_len == 0 {
            Option::none()
        } else {
            self.elements_len -= 1;
            let element = self.elements[self.elements_len];
            Option::some(element)
        }
    }

    // Peek at top element without removing it
    pub fn peek(self) -> Option<StackElement> {
        if self.elements_len == 0 {
            Option::none()
        } else {
            let top_index = self.elements_len - 1;
            Option::some(self.elements[top_index])
        }
    }

    // Get current stack size
    pub fn stack_size(self) -> u32 {
        self.elements_len
    }

    // Check if stack is empty
    pub fn is_empty(self) -> bool {
        self.elements_len == 0
    }

    // OP_DUP - Duplicate the top stack item (essential for P2PKH)
    pub fn dup(&mut self) -> bool {
        if self.elements_len == 0 {
            false  // Can't duplicate from empty stack
        } else {
            let top_index = self.elements_len - 1;
            let top_element = self.elements[top_index];
            self.push(top_element);
            true
        }
    }

    // OP_DROP - Remove the top stack item
    pub fn drop(&mut self) -> bool {
        if self.elements_len == 0 {
            false  // Can't drop from empty stack
        } else {
            let _ = self.pop();
            true
        }
    }
}

// Helper functions for creating common stack elements

// Create element from number
pub fn element_from_number(num: i64) -> StackElement {
    StackElement::from_number(num)
}

// Create element from bytes
pub fn element_from_bytes(data: [u8]) -> StackElement {
    StackElement::from_bytes(data)
}

// Create empty element (represents false/zero)
pub fn empty_element() -> StackElement {
    StackElement::from_bytes([])
}

// Create true element (non-zero)
pub fn true_element() -> StackElement {
    StackElement::from_bytes([1])
}