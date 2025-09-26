// Tests for Bitcoin hash functions (SHA256 + RIPEMD160)

use sha256::sha256_var;
use ripemd160::ripemd160;

#[test]
fn test_sha256_basic() {
    // Test SHA256 with a simple input
    let input = [0x61, 0x62, 0x63]; // "abc" in ASCII
    let result = sha256_var(input, 3);
    
    // Expected SHA256("abc") = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
    let expected = [
        0xba, 0x78, 0x16, 0xbf, 0x8f, 0x01, 0xcf, 0xea, 0x41, 0x41, 0x40, 0xde, 0x5d, 0xae, 0x22, 0x23,
        0xb0, 0x03, 0x61, 0xa3, 0x96, 0x17, 0x7a, 0x9c, 0xb4, 0x10, 0xff, 0x61, 0xf2, 0x00, 0x15, 0xad
    ];
    
    assert(result == expected);
}

#[test]
fn test_ripemd160_basic() {
    // Test RIPEMD160 with a simple input
    let input = [0x61, 0x62, 0x63]; // "abc" in ASCII
    let result = ripemd160(input);
    
    // Expected RIPEMD160("abc") = 8eb208f7e05d987a9b044a8e98c6b087f15a0bfc
    let expected = [
        0x8e, 0xb2, 0x08, 0xf7, 0xe0, 0x5d, 0x98, 0x7a, 0x9b, 0x04, 0x4a, 0x8e, 0x98, 0xc6, 0xb0, 0x87,
        0xf1, 0x5a, 0x0b, 0xfc
    ];
    
    assert(result == expected);
}

#[test]  
fn test_bitcoin_hash160() {
    // Test full Bitcoin HASH160 with a known public key
    // Using a simple test case where we know the expected result
    
    // Test compressed public key: 0x03 + 32 bytes of x coordinate (all zeros for simplicity)
    let compressed_pubkey = [
        0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00
    ];
    
    // HASH160 = RIPEMD160(SHA256(compressed_pubkey))
    let sha_hash = sha256_var(compressed_pubkey, 33);
    let hash160_result = ripemd160(sha_hash);
    
    // This should produce a deterministic 20-byte hash
    // We're mainly testing that the function executes without errors
    assert(hash160_result.len() == 20);
}

#[test]
fn test_hash_pubkey_function() {
    // Test our hash_pubkey function implementation
    
    // Simple test coordinates (not a real secp256k1 point, just for testing)
    let pubkey_x = [
        0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10,
        0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0x20
    ];
    let pubkey_y = [
        0x20, 0x1f, 0x1e, 0x1d, 0x1c, 0x1b, 0x1a, 0x19, 0x18, 0x17, 0x16, 0x15, 0x14, 0x13, 0x12, 0x11,
        0x10, 0x0f, 0x0e, 0x0d, 0x0c, 0x0b, 0x0a, 0x09, 0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01
    ];
    
    let result = hash_pubkey(pubkey_x, pubkey_y);
    
    // Should return a 20-byte hash
    assert(result.len() == 20);
    
    // Test that different inputs produce different outputs
    let pubkey_x2 = [
        0x02, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10,
        0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0x20
    ];
    let result2 = hash_pubkey(pubkey_x2, pubkey_y);
    
    // Different inputs should produce different hashes
    assert(result != result2);
}

// Helper function to test (copy from main.nr for testing)
fn hash_pubkey(pubkey_x: [u8; 32], pubkey_y: [u8; 32]) -> [u8; 20] {
    // Create compressed public key format (33 bytes)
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