use bitcoin::{
    key::PrivateKey,
    Address, Network, PublicKey,
    Transaction, TxIn, TxOut, Txid,
    script::{Builder, PushBytesBuf},
    sighash::{SighashCache, EcdsaSighashType},
    secp256k1::{Secp256k1, Message, SecretKey, rand::rngs::OsRng as SecpRng},
    hashes::{sha256, ripemd160, Hash},
    Amount, OutPoint,
};
use clap::{Parser, Subcommand};
use colored::*;
use std::str::FromStr;
use std::fs;
use serde_json::json;

#[derive(Parser)]
#[command(name = "bitcoin-tx")]
#[command(about = "Bitcoin transaction tools for ZK circuit testing")]
struct Cli {
    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Generate a new Bitcoin wallet
    Wallet,
    /// Load wallet from saved file
    LoadWallet {
        /// Wallet file path
        #[arg(long)]
        file: String,
    },
    /// Create and sign a P2PKH transaction
    Transaction {
        /// Private key in WIF format OR wallet file path (use --wallet-file)
        #[arg(long)]
        private_key: Option<String>,
        /// Load private key from wallet file
        #[arg(long)]
        wallet_file: Option<String>,
        /// UTXO transaction ID
        #[arg(long)]
        utxo_txid: String,
        /// UTXO output index
        #[arg(long)]
        utxo_vout: u32,
        /// UTXO amount in satoshis
        #[arg(long)]
        utxo_amount: u64,
        /// Recipient address
        #[arg(long)]
        to_address: String,
        /// Amount to send in satoshis
        #[arg(long)]
        amount: u64,
    },
    /// Extract signature data from a signed transaction
    Extract {
        /// Signed transaction in hex format
        #[arg(long)]
        tx_hex: String,
    },
    /// Broadcast a transaction to testnet4 network
    Broadcast {
        /// Transaction hex to broadcast
        #[arg(long)]
        tx_hex: String,
    },
}

#[tokio::main]
async fn main() {
    let cli = Cli::parse();

    match cli.command {
        Commands::Wallet => generate_wallet(),
        Commands::LoadWallet { file } => load_wallet(file),
        Commands::Transaction {
            private_key,
            wallet_file,
            utxo_txid,
            utxo_vout,
            utxo_amount,
            to_address,
            amount,
        } => {
            let wif_key = if let Some(key) = private_key {
                key
            } else if let Some(file) = wallet_file {
                load_private_key_from_file(file)
            } else {
                eprintln!("❌ Must provide either --private-key or --wallet-file");
                return;
            };
            create_transaction(wif_key, utxo_txid, utxo_vout, utxo_amount, to_address, amount)
        },
        Commands::Extract { tx_hex } => extract_signature_data(tx_hex),
        Commands::Broadcast { tx_hex } => broadcast_transaction(tx_hex).await,
    }
}

fn generate_wallet() {
    println!("{}", "🔑 Generating new Bitcoin Testnet4 wallet...".bright_green());

    let secp = Secp256k1::new();
    let mut rng = SecpRng;
    
    // Generate random private key
    let secret_key = SecretKey::new(&mut rng);
    let private_key = PrivateKey::new(secret_key, Network::Testnet);
    let public_key = PublicKey::from_private_key(&secp, &private_key);
    
    // Generate P2PKH address (legacy format) for ZK circuit compatibility
    let address = Address::p2pkh(&public_key, Network::Testnet);
    
    println!("\n{}", "✅ Testnet4 Wallet Generated:".bright_blue());
    println!("Private Key (WIF): {}", private_key.to_wif().yellow());
    println!("Public Key: {}", public_key.to_string().cyan());
    println!("Address (P2PKH): {}", address.to_string().green());
    
    // Save wallet data to file
    let wallet_data = json!({
        "network": "testnet4",
        "private_key_wif": private_key.to_wif(),
        "public_key": public_key.to_string(),
        "address": address.to_string(),
        "generated_at": std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_secs()
    });
    
    let wallet_filename = format!("wallet_{}.json", address.to_string());
    match fs::write(&wallet_filename, serde_json::to_string_pretty(&wallet_data).unwrap()) {
        Ok(_) => println!("💾 Wallet saved to: {}", wallet_filename.green()),
        Err(e) => println!("❌ Failed to save wallet: {}", e.to_string().red()),
    }
    
    println!("\n{}", "💡 Next Steps:".bright_yellow());
    println!("1. Fund this address using a Testnet4 faucet:");
    println!("   - https://bitcoinfaucet.uo1.net/");
    println!("   - https://testnet-faucet.com/btc-testnet4/");
    println!("   - https://coinfaucet.eu/en/btc-testnet4/");
    println!("2. Check balance on block explorer:");
    println!("   - https://mempool.space/testnet4/address/{}", address);
    println!("3. Use wallet file for transactions!");
}

fn load_wallet(file_path: String) {
    match fs::read_to_string(&file_path) {
        Ok(content) => {
            match serde_json::from_str::<serde_json::Value>(&content) {
                Ok(wallet_data) => {
                    println!("{}", "📁 Wallet Loaded Successfully!".bright_green());
                    println!("Network: {}", wallet_data["network"].as_str().unwrap_or("unknown").yellow());
                    println!("Address: {}", wallet_data["address"].as_str().unwrap_or("unknown").cyan());
                    println!("Public Key: {}", wallet_data["public_key"].as_str().unwrap_or("unknown").green());
                    println!("Generated: {}", wallet_data["generated_at"].to_string().magenta());
                    
                    if let Some(address) = wallet_data["address"].as_str() {
                        println!("\n{}", "🔍 Check balance at:".bright_blue());
                        println!("https://mempool.space/testnet4/address/{}", address);
                    }
                },
                Err(e) => println!("❌ Invalid wallet file format: {}", e.to_string().red()),
            }
        },
        Err(e) => println!("❌ Failed to read wallet file: {}", e.to_string().red()),
    }
}

fn load_private_key_from_file(file_path: String) -> String {
    match fs::read_to_string(&file_path) {
        Ok(content) => {
            match serde_json::from_str::<serde_json::Value>(&content) {
                Ok(wallet_data) => {
                    wallet_data["private_key_wif"].as_str().unwrap_or("").to_string()
                },
                Err(_) => {
                    eprintln!("❌ Invalid wallet file format");
                    std::process::exit(1);
                }
            }
        },
        Err(_) => {
            eprintln!("❌ Failed to read wallet file");
            std::process::exit(1);
        }
    }
}

fn create_transaction(
    private_key_wif: String,
    utxo_txid: String,
    utxo_vout: u32,
    utxo_amount: u64,
    to_address: String,
    amount: u64,
) {
    println!("{}", "⚡ Creating Bitcoin P2PKH transaction...".bright_green());

    // Parse inputs
    let private_key = PrivateKey::from_wif(&private_key_wif).expect("Invalid private key");
    let utxo_txid = Txid::from_str(&utxo_txid).expect("Invalid TXID");
    let to_address = Address::from_str(&to_address)
        .expect("Invalid address")
        .require_network(Network::Testnet)
        .expect("Wrong network");
    
    let secp = Secp256k1::new();
    let public_key = PublicKey::from_private_key(&secp, &private_key);
    let from_address = Address::p2pkh(&public_key, Network::Testnet);
    
    // Calculate fee (simple: 1000 sats)
    let fee = 1000;
    let change_amount = utxo_amount - amount - fee;
    
    println!("\n{}", "📝 Transaction Details:".bright_blue());
    println!("From: {}", from_address.to_string().cyan());
    println!("To: {}", to_address.to_string().green());
    println!("Amount: {} sats", amount.to_string().yellow());
    println!("Fee: {} sats", fee.to_string().red());
    println!("Change: {} sats", change_amount.to_string().magenta());
    
    // Create transaction inputs
    let outpoint = OutPoint::new(utxo_txid, utxo_vout);
    let input = TxIn {
        previous_output: outpoint,
        script_sig: bitcoin::ScriptBuf::new(), // Will be filled after signing
        sequence: bitcoin::Sequence::ENABLE_RBF_NO_LOCKTIME,
        witness: bitcoin::Witness::new(),
    };
    
    // Create transaction outputs
    let mut outputs = vec![
        TxOut {
            value: Amount::from_sat(amount),
            script_pubkey: to_address.script_pubkey(),
        }
    ];
    
    // Add change output if needed
    if change_amount > 0 {
        outputs.push(TxOut {
            value: Amount::from_sat(change_amount),
            script_pubkey: from_address.script_pubkey(),
        });
    }
    
    // Create unsigned transaction
    let mut tx = Transaction {
        version: bitcoin::transaction::Version::TWO,
        lock_time: bitcoin::absolute::LockTime::ZERO,
        input: vec![input],
        output: outputs,
    };
    
    // Sign the transaction
    let script_pubkey = from_address.script_pubkey();
    let sighash_cache = SighashCache::new(&tx);
    
    let sighash = sighash_cache
        .legacy_signature_hash(0, &script_pubkey, EcdsaSighashType::All.to_u32())
        .expect("Failed to compute sighash");
        
    let message = Message::from_digest_slice(sighash.as_ref()).expect("Invalid message");
    let signature = secp.sign_ecdsa(&message, &private_key.inner);
    
    // Create scriptSig
    let mut sig_with_hashtype = signature.serialize_der().to_vec();
    sig_with_hashtype.push(EcdsaSighashType::All as u8);
    
    // Convert Vec<u8> to PushBytesBuf for script building
    let sig_push_bytes = PushBytesBuf::try_from(sig_with_hashtype).expect("Signature too large");
    let pubkey_push_bytes = PushBytesBuf::try_from(public_key.to_bytes()).expect("Public key too large");
    
    let script_sig = Builder::new()
        .push_slice(&sig_push_bytes)
        .push_slice(&pubkey_push_bytes)
        .into_script();
    
    tx.input[0].script_sig = script_sig;
    
    println!("\n{}", "✅ Transaction Signed!".bright_green());
    println!("Raw Transaction: {}", bitcoin::consensus::encode::serialize_hex(&tx).yellow());
    
    // Extract signature data for ZK testing
    extract_signature_components(&signature, &public_key, sighash.as_ref());
}

fn extract_signature_data(tx_hex: String) {
    println!("{}", "🔍 Extracting signature data from transaction...".bright_green());
    
    let tx_bytes = hex::decode(&tx_hex).expect("Invalid hex transaction");
    let tx: Transaction = bitcoin::consensus::encode::deserialize(&tx_bytes).expect("Invalid transaction");
    
    println!("\n{}", "📋 Transaction Analysis:".bright_blue());
    println!("TXID: {}", tx.compute_txid().to_string().yellow());
    println!("Inputs: {}", tx.input.len().to_string().cyan());
    println!("Outputs: {}", tx.output.len().to_string().green());
    
    // Analyze first input (assuming P2PKH)
    if let Some(input) = tx.input.first() {
        let script_sig = &input.script_sig;
        println!("\n{}", "🔐 ScriptSig Analysis:".bright_blue());
        println!("Script bytes: {}", hex::encode(script_sig.as_bytes()).yellow());
        
        // Try to parse P2PKH scriptSig format: [signature] [pubkey]
        if let Ok(instructions) = script_sig.instructions().collect::<Result<Vec<_>, _>>() {
            if instructions.len() == 2 {
                if let (
                    bitcoin::script::Instruction::PushBytes(sig_bytes),
                    bitcoin::script::Instruction::PushBytes(pubkey_bytes)
                ) = (&instructions[0], &instructions[1]) {
                    
                    println!("Signature (DER + SIGHASH): {}", hex::encode(sig_bytes).cyan());
                    println!("Public Key: {}", hex::encode(pubkey_bytes).green());
                    
                    // Parse DER signature
                    if sig_bytes.len() > 1 {
                        let der_sig = &sig_bytes[..sig_bytes.len()-1]; // Remove SIGHASH_ALL
                        let sighash_type = sig_bytes[sig_bytes.len()-1];
                        
                        println!("DER Signature: {}", hex::encode(der_sig).magenta());
                        println!("SIGHASH Type: 0x{:02x}", sighash_type);
                        
                        // Extract r,s from DER (simplified)
                        if der_sig.len() >= 70 && der_sig[0] == 0x30 {
                            println!("\n{}", "🎯 Ready for ZK Circuit Testing!".bright_green());
                            println!("Use this data in your Noir Prover.toml");
                        }
                    }
                }
            }
        }
    }
}

fn extract_signature_components(
    signature: &bitcoin::secp256k1::ecdsa::Signature,
    public_key: &PublicKey,
    message_hash: &[u8],
) {
    println!("\n{}", "🎯 ZK Circuit Test Data:".bright_green());
    
    // Serialize signature to get r,s components (64 bytes total)
    let sig_bytes = signature.serialize_compact();
    let r_bytes = &sig_bytes[0..32];
    let s_bytes = &sig_bytes[32..64];
    
    // Get secp256k1 point to extract x,y coordinates
    let secp = bitcoin::secp256k1::Secp256k1::new();
    let secp_pubkey = public_key.inner;
    let uncompressed_bytes = secp_pubkey.serialize_uncompressed();
    
    // Uncompressed format: [0x04][32-byte x][32-byte y]
    let pubkey_x = &uncompressed_bytes[1..33];   // Skip 0x04 prefix
    let pubkey_y = &uncompressed_bytes[33..65];
    
    // Calculate pubkey hash for circuit (HASH160 of compressed pubkey)
    let compressed_pubkey = public_key.to_bytes();
    let sha_hash = bitcoin::hashes::sha256::Hash::hash(&compressed_pubkey);
    let ripemd_hash = bitcoin::hashes::ripemd160::Hash::hash(sha_hash.as_byte_array());
    let pubkey_hash = ripemd_hash.as_byte_array();
    
    println!("Message Hash: {}", hex::encode(message_hash).yellow());
    println!("Signature R: {}", hex::encode(r_bytes).cyan());  
    println!("Signature S: {}", hex::encode(s_bytes).magenta());
    println!("Public Key X: {}", hex::encode(pubkey_x).green());
    println!("Public Key Y: {}", hex::encode(pubkey_y).green());
    println!("Pubkey Hash (Address): {}", hex::encode(pubkey_hash).magenta());
    
    println!("\n{}", "📝 Copy this data to your Noir Prover.toml:".bright_blue());
    println!("pubkey_hash = [{}]", format_bytes_array(pubkey_hash));
    println!("signature_r = [{}]", format_bytes_array(r_bytes));
    println!("signature_s = [{}]", format_bytes_array(s_bytes));
    println!("pubkey_x = [{}]", format_bytes_array(pubkey_x));
    println!("pubkey_y = [{}]", format_bytes_array(pubkey_y));
    println!("tx_hash = [{}]", format_bytes_array(message_hash));
}

fn format_bytes_array(bytes: &[u8]) -> String {
    bytes.iter()
        .map(|b| format!("0x{:02x}", b))
        .collect::<Vec<_>>()
        .join(", ")
}

async fn broadcast_transaction(tx_hex: String) {
    println!("{}", "🚀 Broadcasting transaction to Testnet4...".bright_green());
    
    // Use mempool.space API for testnet4
    let url = "https://mempool.space/testnet4/api/tx";
    
    let client = reqwest::Client::new();
    
    println!("Transaction hex: {}", tx_hex.yellow());
    println!("Broadcasting to: {}", url.cyan());
    
    match client.post(url)
        .header("content-type", "application/x-www-form-urlencoded")
        .body(tx_hex.clone())
        .send()
        .await 
    {
        Ok(response) => {
            let status = response.status();
            println!("Response status: {}", status.to_string().cyan());
            
            match response.text().await {
                Ok(body) => {
                    if status.is_success() {
                        println!("{}", "✅ Transaction broadcast successfully!".bright_green());
                        println!("TXID: {}", body.green());
                        println!("Explorer: {}", 
                            format!("https://mempool.space/testnet4/tx/{}", body).cyan());
                    } else {
                        println!("{}", "❌ Broadcast failed!".bright_red());
                        println!("Error: {}", body.red());
                    }
                },
                Err(e) => println!("❌ Failed to read response: {}", e.to_string().red()),
            }
        },
        Err(e) => println!("❌ Failed to broadcast: {}", e.to_string().red()),
    }
}