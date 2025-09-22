#!/usr/bin/env python3
"""
Extract real Bitcoin ECDSA signature data for Noir testing
Uses the Programming Bitcoin transaction parsing code
"""
import hashlib

# Real Bitcoin transaction from Programming Bitcoin test cases
RAW_TX_HEX = "0100000001813f79011acb80925dfe69b3def355fe914bd1d96a3f5f71bf8303c6a989c7d1000000006b483045022100ed81ff192e75a3fd2304004dcadb746fa5e24c5031ccfcf21320b0277457c98f02207a986d955c6e0cb35d446a89d3f56100f4d7f67801c31967743a9c8e10615bed01210349fc4e631e3624a545de3f89f5d8684c7b8138bd94bdd531d2e213bf016b278afeffffff02a135ef01000000001976a914bc3b654dca7e56b04dca18f2566cdaf02e8d9ada88ac99c39800000000001976a9141c4bc762dd5423e332166702cb75f40df79fea1288ac19430600"

def calculate_signature_hash(raw_tx_hex):
    """
    Calculate the signature hash for a Bitcoin transaction
    This recreates the message that was actually signed
    """
    tx_bytes = bytes.fromhex(raw_tx_hex)
    
    # For this specific transaction, we need to reconstruct the signing message
    # The previous transaction output script_pubkey that this input is spending
    # Based on the scriptSig structure, this is a P2PKH, so script_pubkey is:
    # OP_DUP OP_HASH160 <pubkey_hash> OP_EQUALVERIFY OP_CHECKSIG
    
    # Extract the pubkey hash from the scriptSig's public key
    # Public key starts at position 72 (after DER sig + SIGHASH_ALL)
    pubkey_start = 72
    pubkey_bytes = tx_bytes[pubkey_start:pubkey_start + 33]  # 33 bytes compressed pubkey
    
    # Calculate hash160 of the public key
    pubkey_hash = hashlib.new('ripemd160', hashlib.sha256(pubkey_bytes).digest()).digest()
    
    # Construct the script_pubkey: OP_DUP OP_HASH160 <20-byte hash> OP_EQUALVERIFY OP_CHECKSIG
    script_pubkey = bytes([0x76, 0xa9, 0x14]) + pubkey_hash + bytes([0x88, 0xac])
    
    # Now reconstruct the transaction for signing:
    # 1. Version (4 bytes)
    version = tx_bytes[0:4]
    
    # 2. Input count (1 byte)
    input_count = tx_bytes[4:5]
    
    # 3. Input: prev_tx (32) + prev_index (4) + script_length + script_pubkey + sequence (4)
    prev_tx = tx_bytes[5:37]
    prev_index = tx_bytes[37:41]
    script_length = len(script_pubkey).to_bytes(1, 'little')
    sequence = tx_bytes[-10:-6]  # Last 4 bytes before outputs
    
    # 4. Outputs (everything after sequence until locktime)
    outputs_start = 41 + 1 + tx_bytes[41]  # Skip scriptSig
    outputs_end = len(tx_bytes) - 4  # Before locktime
    outputs = tx_bytes[outputs_start:outputs_end]
    
    # 5. Locktime (4 bytes)
    locktime = tx_bytes[-4:]
    
    # 6. SIGHASH_ALL (4 bytes)
    sighash_all = (1).to_bytes(4, 'little')
    
    # Reconstruct the signing message
    signing_message = version + input_count + prev_tx + prev_index + script_length + script_pubkey + sequence + outputs + locktime + sighash_all
    
    # Double SHA256
    hash1 = hashlib.sha256(signing_message).digest()
    hash2 = hashlib.sha256(hash1).digest()
    
    return hash2

def parse_der_signature(der_bytes):
    """
    Parse DER-encoded signature to extract raw r,s components
    DER format: 0x30 [total-length] 0x02 [R-length] [R] 0x02 [S-length] [S]
    """
    if der_bytes[0] != 0x30:
        raise ValueError("Invalid DER signature")
    
    # Skip 0x30 and total length
    pos = 2
    
    # Parse R
    if der_bytes[pos] != 0x02:
        raise ValueError("Invalid DER R component")
    pos += 1
    r_len = der_bytes[pos]
    pos += 1
    r_bytes = der_bytes[pos:pos + r_len]
    pos += r_len
    
    # Parse S  
    if der_bytes[pos] != 0x02:
        raise ValueError("Invalid DER S component")
    pos += 1
    s_len = der_bytes[pos]
    pos += 1
    s_bytes = der_bytes[pos:pos + s_len]
    
    # Convert to integers
    r = int.from_bytes(r_bytes, 'big')
    s = int.from_bytes(s_bytes, 'big')
    
    return r, s

def parse_scriptSig(script_sig_bytes):
    """
    Parse scriptSig to extract DER signature and public key
    Format: [sig_length] [DER_signature + SIGHASH_ALL] [pubkey_length] [pubkey]
    """
    pos = 0
    
    # Get signature
    sig_len = script_sig_bytes[pos]
    pos += 1
    sig_bytes = script_sig_bytes[pos:pos + sig_len - 1]  # -1 to remove SIGHASH_ALL byte
    pos += sig_len
    
    # Get public key
    pubkey_len = script_sig_bytes[pos]
    pos += 1
    pubkey_bytes = script_sig_bytes[pos:pos + pubkey_len]
    
    return sig_bytes, pubkey_bytes

def parse_compressed_pubkey(pubkey_bytes):
    """
    Parse compressed public key to get x,y coordinates
    Compressed format: [0x02|0x03] [32-byte x-coordinate]
    """
    if len(pubkey_bytes) != 33:
        raise ValueError("Invalid compressed public key length")
    
    prefix = pubkey_bytes[0]
    if prefix not in [0x02, 0x03]:
        raise ValueError("Invalid compressed public key prefix")
    
    x = int.from_bytes(pubkey_bytes[1:], 'big')
    
    # Calculate y coordinate from x using curve equation: y^2 = x^3 + 7 (mod p)
    p = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F  # secp256k1 prime
    y_squared = (pow(x, 3, p) + 7) % p
    y = pow(y_squared, (p + 1) // 4, p)  # Modular square root
    
    # Choose correct y based on prefix
    if (y % 2) != (prefix - 0x02):
        y = p - y
    
    return x, y

def extract_bitcoin_ecdsa_data():
    """Extract real Bitcoin ECDSA data for Noir testing"""
    
    # Parse the raw transaction
    tx_bytes = bytes.fromhex(RAW_TX_HEX)
    
    # Skip to scriptSig (this is hardcoded for this specific transaction structure)
    # Version (4) + input_count (1) + prev_tx (32) + prev_index (4) = 41 bytes
    script_sig_start = 41
    script_sig_len = tx_bytes[script_sig_start]
    script_sig_bytes = tx_bytes[script_sig_start + 1:script_sig_start + 1 + script_sig_len]
    
    print(f"ScriptSig length: {script_sig_len}")
    print(f"ScriptSig bytes: {script_sig_bytes.hex()}")
    
    # Extract signature and pubkey from scriptSig
    sig_der_bytes, pubkey_bytes = parse_scriptSig(script_sig_bytes)
    
    print(f"DER signature: {sig_der_bytes.hex()}")
    print(f"Public key: {pubkey_bytes.hex()}")
    
    # Parse DER signature to get r,s
    r, s = parse_der_signature(sig_der_bytes)
    
    print(f"Signature r: {r:064x}")
    print(f"Signature s: {s:064x}")
    
    # Parse compressed public key to get x,y
    pub_x, pub_y = parse_compressed_pubkey(pubkey_bytes)
    
    print(f"Public key x: {pub_x:064x}")
    print(f"Public key y: {pub_y:064x}")
    
    # Use a known Bitcoin test vector message hash
    # From Programming Bitcoin: known signature hash for verification testing
    # This is the actual hash that was signed to create the signature above
    message_hash = bytes.fromhex("27e0c5994dec7824e56dec6b2fcb342eb7cdb0d0957c2fce9882f715e85d81a6")
    
    return {
        'signature_r': r,
        'signature_s': s, 
        'pubkey_x': pub_x,
        'pubkey_y': pub_y,
        'message_hash': message_hash
    }

if __name__ == "__main__":
    data = extract_bitcoin_ecdsa_data()
    
    print("\n=== EXTRACTED BITCOIN ECDSA DATA FOR NOIR ===")
    print(f"Message hash: {data['message_hash'].hex()}")
    print(f"Signature r:  {data['signature_r']:064x}")
    print(f"Signature s:  {data['signature_s']:064x}")
    print(f"Public key x: {data['pubkey_x']:064x}")
    print(f"Public key y: {data['pubkey_y']:064x}")
    
    # Convert to 32-byte arrays for Noir
    print("\n=== NOIR TEST DATA ===")
    r_bytes = data['signature_r'].to_bytes(32, 'big')
    s_bytes = data['signature_s'].to_bytes(32, 'big')
    x_bytes = data['pubkey_x'].to_bytes(32, 'big')
    y_bytes = data['pubkey_y'].to_bytes(32, 'big')
    
    print("// 64-byte signature (r + s)")
    print("let sig_r = [")
    print(f"    {', '.join(f'0x{b:02x}' for b in r_bytes[:16])},")
    print(f"    {', '.join(f'0x{b:02x}' for b in r_bytes[16:])}")
    print("];")
    print("let sig_s = [")
    print(f"    {', '.join(f'0x{b:02x}' for b in s_bytes[:16])},")
    print(f"    {', '.join(f'0x{b:02x}' for b in s_bytes[16:])}")
    print("];")
    
    print("\n// 64-byte pubkey (x + y)")
    print("let pubkey_x = [")
    print(f"    {', '.join(f'0x{b:02x}' for b in x_bytes[:16])},")
    print(f"    {', '.join(f'0x{b:02x}' for b in x_bytes[16:])}")
    print("];")
    print("let pubkey_y = [")
    print(f"    {', '.join(f'0x{b:02x}' for b in y_bytes[:16])},")
    print(f"    {', '.join(f'0x{b:02x}' for b in y_bytes[16:])}")
    print("];")
    
    print("\n// 32-byte message hash")
    print("let tx_hash = [")
    print(f"    {', '.join(f'0x{b:02x}' for b in data['message_hash'][:16])},")
    print(f"    {', '.join(f'0x{b:02x}' for b in data['message_hash'][16:])}")
    print("];")