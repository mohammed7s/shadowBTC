// Core data types for Bitcoin Script execution - Simple approach

// Removed BoundedVec import - using fixed arrays instead

// Maximum sizes - optimized for real Bitcoin signatures and pubkeys
pub global MAX_ELEMENT_SIZE: u32 = 64;     // Full Bitcoin signature/pubkey size (32r + 32s or 32x + 32y)
pub global MAX_STACK_SIZE: u32 = 16;       // Keep stack small for ZK efficiency

// A single element on the Bitcoin script stack
// Simple approach: store as bytes, convert to numbers when needed
pub struct StackElement {
    pub data: [u8; MAX_ELEMENT_SIZE],       // Fixed-size byte array (avoids nested slices)
    pub length: u32,                        // How many bytes are actually used
}

impl StackElement {
    // Create element from raw bytes
    pub fn from_bytes(data: [u8]) -> Self {
        let mut fixed_data = [0; MAX_ELEMENT_SIZE];
        let data_len = data.len();
        
        // Copy input data to fixed array
        for i in 0..data_len {
            fixed_data[i] = data[i];
        }
        
        StackElement {
            data: fixed_data,
            length: data_len as u32,
        }
    }

    // Create element from a number (Bitcoin-compatible encoding) - OPTIMIZED with unconstrained
    pub fn from_number(num: i64) -> Self {
        // Safety: 'element' is properly constrained below in 'assert(num == reconstructed_num);'
        let element = unsafe { i64_to_element(num) };

        // Verify using cheap multiplication-based reconstruction
        let reconstructed_num = element.to_number();
        assert(num == reconstructed_num);
        element
    }

    // Convert to number (Bitcoin-compatible decoding)
    pub fn to_number(self) -> i64 {
        // Empty element represents zero
        if self.length == 0 {
            0
        } else {
            // Extract magnitude from little-endian bytes
            let mut result: u64 = 0;
            let mut is_negative = false;
            
            // Process all bytes except potentially the last one
            for i in 0..8 { // Fixed bound, check length inside
                if i < (self.length - 1) {
                    let byte_val = self.data[i] as u64;
                    // Use multiplication instead of bit shift for Noir compatibility
                    let mut multiplier: u64 = 1;
                    for _ in 0..i {
                        multiplier = multiplier * 256;
                    }
                    result = result + (byte_val * multiplier);
                }
            }
            
            // Handle the last byte (may contain sign bit)
            if self.length > 0 {
                let last_byte = self.data[(self.length - 1)];
                is_negative = (last_byte & 128) != 0;
                
                // Add the magnitude part of the last byte
                let magnitude_part = (last_byte & 127) as u64;
                let mut last_multiplier: u64 = 1;
                for j in 0..8 { // Fixed bound
                    if j < (self.length - 1) {
                        last_multiplier = last_multiplier * 256;
                    }
                }
                result = result + (magnitude_part * last_multiplier);
            }
            
            // Convert to signed result
            if is_negative {
                -(result as i64)
            } else {
                result as i64
            }
        }
    }

    // Check if element represents "true" in Bitcoin script context
    // Empty or all zeros = false, anything else = true
    pub fn is_true(self) -> bool {
        if self.length == 0 {
            false
        } else {
            let mut has_nonzero = false;
            // Check only the actual length, with a reasonable bound
            let check_len = if self.length > 100 { 100 } else { self.length };
            for i in 0..50 { // Use MAX_ELEMENT_SIZE as bound
                if (i < check_len) & (self.data[i] != 0) {
                    has_nonzero = true;
                }
            }
            has_nonzero
        }
    }

    // Check equality with another element
    pub fn equals(self, other: StackElement) -> bool {
        if self.length != other.length {
            false
        } else {
            let mut all_equal = true;
            // Use fixed loop bound
            for i in 0..50 { // MAX_ELEMENT_SIZE
                if (i < self.length) & (self.data[i] != other.data[i]) {
                    all_equal = false;
                }
            }
            all_equal
        }
    }

    // Get element size
    pub fn size(self) -> u32 {
        self.length
    }
}

// The main Bitcoin script stack
pub struct Stack {
    pub elements: [StackElement; MAX_STACK_SIZE],  // Fixed array for main stack
    pub alt_elements: [StackElement; MAX_STACK_SIZE], // Fixed array for alt stack
    pub elements_len: u32,  // Manual size tracking for main stack
    pub alt_elements_len: u32,  // Manual size tracking for alt stack
}

impl Stack {
    // Create a new empty stack
    pub fn new() -> Self {
        let empty_element = StackElement {
            data: [0; MAX_ELEMENT_SIZE],
            length: 0,
        };
        Stack {
            elements: [empty_element; MAX_STACK_SIZE],
            alt_elements: [empty_element; MAX_STACK_SIZE],
            elements_len: 0,
            alt_elements_len: 0,
        }
    }
}

// UNCONSTRAINED: Expensive division-based number to bytes conversion
unconstrained fn i64_to_element(num: i64) -> StackElement {
    let mut fixed_data = [0; MAX_ELEMENT_SIZE];
    
    // Handle zero as empty (Bitcoin standard)
    if num == 0 {
        StackElement {
            data: fixed_data,
            length: 0,
        }
    } else {
        // Convert to little-endian bytes (expensive divisions here - but unconstrained!)
        let mut abs_num = if num < 0 { (-num) as u64 } else { num as u64 };
        let is_negative = num < 0;
        let mut length = 0;
        
        // Extract bytes in little-endian order (fixed loop bound)
        for _ in 0..8 { // Max 8 bytes for i64
            if abs_num > 0 {
                fixed_data[length] = (abs_num & 255) as u8;
                abs_num = abs_num / 256; // EXPENSIVE DIVISION - but unconstrained!
                length += 1;
            }
        }
        
        // Handle sign bit according to Bitcoin rules
        if is_negative {
            // If high bit of last byte is set, need extra byte for sign
            if (length > 0) & ((fixed_data[length - 1] & 128) != 0) {
                fixed_data[length] = 128;
                length += 1;
            } else if length > 0 {
                // Set sign bit in last byte
                fixed_data[length - 1] = fixed_data[length - 1] | 128;
            }
        } else {
            // Positive number: if high bit set, need extra zero byte
            if (length > 0) & ((fixed_data[length - 1] & 128) != 0) {
                fixed_data[length] = 0;
                length += 1;
            }
        }
        
        StackElement {
            data: fixed_data,
            length: length as u32,
        }
    }
}