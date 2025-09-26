# Bitcoin Privacy Pool - Commitment & Discovery Specification

## Commitment Scheme

The privacy pool uses a recipient-based commitment scheme that ensures privacy and prevents balance enumeration attacks. Each commitment is generated as `keccak256(abi.encode(recipient_pubkey, randomness))` where `recipient_pubkey` is the intended recipient's Bitcoin public key (64 bytes) and `randomness` is a 32-byte value chosen by the sender. This approach ensures that commitments are unlinkable to sender identities and cannot be enumerated by observers, as the randomness is only known to the sender and recipient.

## Note Discovery

Recipients discover their commitments through off-chain communication with senders. When Alice sends funds to Bob, she generates the commitment using Bob's public key and random nonce, deposits it to the pool, then communicates the randomness to Bob through existing channels (Signal, email, etc.). Bob can then verify his ownership by recomputing `keccak256(abi.encode(bob_pubkey, randomness))` and checking if this commitment exists in the contract. This approach provides strong privacy guarantees while remaining practical for real-world usage where sender-recipient communication already exists.