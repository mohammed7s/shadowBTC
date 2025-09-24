// Bitcoin Script Opcodes Implementation
// Core operations needed for P2PKH and P2SH script verification

use crate::types::{Stack, StackElement};
use crate::stack::{true_element, empty_element};
use sha256::sha256_var;
use ripemd160::ripemd160;

// For now, we'll implement the essential opcodes needed for P2PKH scripts:
// OP_DUP, OP_HASH160, OP_EQUAL, OP_EQUALVERIFY, OP_CHECKSIG

impl Stack {
    // OP_HASH160 - Hash top stack item with RIPEMD160(SHA256(x))
    // Essential for P2PKH scripts - NOW WITH REAL BITCOIN HASH FUNCTIONS!
    pub fn op_hash160(&mut self) -> bool {
        if self.elements_len == 0 {
            false // Cannot hash empty stack
        } else {
            let element = self.pop().unwrap();
            
            // Extract the actual data from the stack element
            let mut input_data = [0; 64]; // MAX_ELEMENT_SIZE buffer
            for i in 0..64 {
                if i < element.length {
                    input_data[i] = element.data[i];
                }
            }
            
            // REAL Bitcoin HASH160 = RIPEMD160(SHA256(input))
            let sha_hash = sha256_var(input_data, element.length as u64);
            let hash160_result = ripemd160(sha_hash);
            
            // Convert hash result to StackElement
            let mut hash_data = [0; 64]; // MAX_ELEMENT_SIZE
            for i in 0..20 {
                hash_data[i] = hash160_result[i];
            }
            
            let hash_element = StackElement {
                data: hash_data,
                length: 20,
            };
            
            self.push(hash_element);
            true
        }
    }
    
    // OP_EQUAL - Remove two items, push true if equal, false otherwise
    pub fn op_equal(&mut self) -> bool {
        if self.elements_len < 2 {
            false // Need at least 2 elements
        } else {
            let second = self.pop().unwrap();
            let first = self.pop().unwrap();
            
            if first.equals(second) {
                self.push(true_element());
            } else {
                self.push(empty_element()); // Empty = false in Bitcoin
            }
            true
        }
    }
    
    // OP_EQUALVERIFY - OP_EQUAL followed by OP_VERIFY
    // Returns false if not equal OR if verification fails
    pub fn op_equalverify(&mut self) -> bool {
        // First do OP_EQUAL
        if self.op_equal() {
            // Then verify the result (OP_VERIFY)
            if self.elements_len == 0 {
                false
            } else {
                let result = self.pop().unwrap();
                result.is_true() // Must be true to pass verification
            }
        } else {
            false
        }
    }
    
    // OP_CHECKSIG - Simple ECDSA signature verification
    pub fn op_checksig(&mut self, tx_hash: [u8; 32]) -> bool {
        if self.elements_len < 2 {
            self.push(empty_element()); // Not enough elements = false
            true
        } else {
        
        // Get signature and pubkey from stack (don't pop yet, just read)
        let pubkey_element = self.elements[self.elements_len - 1];
        let sig_element = self.elements[self.elements_len - 2];
        
        // Pop both elements
        self.elements_len -= 2;
        
        // Extract public key coordinates (64 bytes: 32 x + 32 y)
        let mut pub_key_x = [0; 32];
        let mut pub_key_y = [0; 32];
        for i in 0..32 {
            if i < pubkey_element.length {
                pub_key_x[i] = pubkey_element.data[i];
            }
            if (i + 32) < pubkey_element.length {
                pub_key_y[i] = pubkey_element.data[i + 32];
            }
        }
        
        // Extract 64-byte signature (r,s format)
        let mut signature = [0; 64];
        for i in 0..64 {
            if i < sig_element.length {
                signature[i] = sig_element.data[i];
            }
        }
        
        // ECDSA verification using Noir's secp256k1
        let is_valid = std::ecdsa_secp256k1::verify_signature(pub_key_x, pub_key_y, signature, tx_hash);
        
        if is_valid {
            self.push(true_element());
        } else {
            self.push(empty_element());
        }
        
        is_valid
        }
    }
}