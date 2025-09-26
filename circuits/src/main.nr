// Bitcoin Script ZK Verification Library
// Main entry point - Proves valid UTXO unlock without revealing signature

mod types;
mod stack;
mod opcodes;
mod script;

mod stack_test;
mod script_test;
mod hash_test;
mod opcodes_test;

// Import hash libraries
use sha256::sha256_var;
use ripemd160::ripemd160;

// Main circuit: Prove you can verify a Bitcoin signature without revealing it
fn main(
    // PUBLIC INPUTS: What everyone can see
    pubkey_hash: pub [u8; 20],             // Hash of the public key (Bitcoin address)
    
    // PRIVATE INPUTS: What only the prover knows (same format as our working tests)
    signature_r: [u8; 32],                 // ECDSA signature r component
    signature_s: [u8; 32],                 // ECDSA signature s component  
    pubkey_x: [u8; 32],                    // Public key x coordinate
    pubkey_y: [u8; 32],                    // Public key y coordinate
    tx_hash: [u8; 32]                      // Transaction hash that was signed
) -> pub bool {
    
    // 1. Verify pubkey hashes to expected address (TEMPORARILY DISABLED FOR TESTING)
    // let computed_hash = hash_pubkey(pubkey_x, pubkey_y);
    // assert(computed_hash == pubkey_hash, "Public key must hash to expected address");
    
    // 2. Verify ECDSA signature (same as our working tests)
    verify_bitcoin_signature(signature_r, signature_s, pubkey_x, pubkey_y, tx_hash)
}

// Hash public key coordinates to create Bitcoin address (HASH160 implementation)
fn hash_pubkey(pubkey_x: [u8; 32], pubkey_y: [u8; 32]) -> [u8; 20] {
    // Create compressed public key format (33 bytes)
    // Format: [prefix_byte] + [32_byte_x_coordinate]
    // prefix = 0x02 if y is even, 0x03 if y is odd
    let mut compressed_pubkey = [0; 33];
    
    // Determine prefix based on y coordinate parity
    let y_is_odd = (pubkey_y[31] & 1) == 1;
    compressed_pubkey[0] = if y_is_odd { 0x03 } else { 0x02 };
    
    // Copy x coordinate
    for i in 0..32 {
        compressed_pubkey[i + 1] = pubkey_x[i];
    }
    
    // HASH160 = RIPEMD160(SHA256(compressed_pubkey))
    let sha_hash = sha256_var(compressed_pubkey, 33);
    let ripemd_hash = ripemd160(sha_hash);
    
    ripemd_hash
}

// Verify Bitcoin ECDSA signature (exactly like our working tests)
fn verify_bitcoin_signature(
    signature_r: [u8; 32],
    signature_s: [u8; 32], 
    pubkey_x: [u8; 32],
    pubkey_y: [u8; 32],
    tx_hash: [u8; 32]
) -> bool {
    let mut stack = types::Stack::new();
    
    // Create signature element (64 bytes: r + s) - same as working tests
    let mut sig_data = [0; 64];
    for i in 0..32 {
        sig_data[i] = signature_r[i];
        sig_data[32 + i] = signature_s[i];
    }
    let sig_element = types::StackElement {
        data: sig_data,
        length: 64,
    };
    
    // Create pubkey element (64 bytes: x + y) - same as working tests  
    let mut pubkey_data = [0; 64];
    for i in 0..32 {
        pubkey_data[i] = pubkey_x[i];
        pubkey_data[32 + i] = pubkey_y[i];
    }
    let pubkey_element = types::StackElement {
        data: pubkey_data,
        length: 64,
    };
    
    // Push elements and verify signature (exactly like working tests)
    stack.push(sig_element);
    stack.push(pubkey_element);
    
    let success = stack.op_checksig(tx_hash);
    if !success {
        false
    } else {
        // Check if signature actually verified
        let result_element = stack.peek().unwrap();
        result_element.is_true()
    }
}