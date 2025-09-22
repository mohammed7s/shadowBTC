// Bitcoin Script ZK Verification Library
// Main entry point - Proves valid UTXO unlock without revealing signature

mod types;
mod stack;
mod opcodes;
mod script;

mod stack_test;
mod script_test;

// Main circuit: Prove you can unlock a UTXO without revealing signature
fn main(
    // PUBLIC INPUTS: What everyone can see
    utxo_script_hash: pub [u8; 20],        // The UTXO's script hash from blockchain
    
    // PRIVATE INPUTS: What only the prover knows
    script_sig: [u8; 25],                  // Unlocking script (signature + pubkey)
    script_pubkey: [u8; 25]                // Locking script from UTXO
) -> pub bool {
    
    // 1. Extract and verify script hash matches UTXO commitment
    let extracted_hash = extract_script_hash(script_pubkey);
    assert(extracted_hash == utxo_script_hash, "Script hash must match UTXO");
    
    // 2. Execute Bitcoin script: script_sig + script_pubkey
    execute_combined_script(script_sig, script_pubkey)
}

// Extract script hash from raw script bytes (for P2SH verification)
fn extract_script_hash(script: [u8; 25]) -> [u8; 20] {
    // For now, return first 20 bytes as placeholder
    // TODO: Implement proper HASH160(script) extraction
    let mut hash = [0; 20];
    for i in 0..20 {
        hash[i] = script[i];
    }
    hash
}

// Execute combined script_sig + script_pubkey using existing script engine
fn execute_combined_script(script_sig: [u8; 25], script_pubkey: [u8; 25]) -> bool {
    let stack = types::Stack::new();
    
    // Combine scripts into single execution array
    let mut combined_script = [0; 50];
    
    // Copy script_sig first
    for i in 0..25 {
        combined_script[i] = script_sig[i];
    }
    
    // Copy script_pubkey after script_sig  
    for i in 0..25 {
        combined_script[25 + i] = script_pubkey[i];
    }
    
    // Execute using existing script engine (length = 50 for full combined script)
    script::execute_script(combined_script, 50, stack)
}