// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title BitcoinPrivacyPool
 * @dev Simple privacy pool for Bitcoin UTXOs with fixed 1000 satoshi denominations
 * @notice Allows private deposits and withdrawals - backend handles gas via master account
 */
contract BitcoinPrivacyPool {
    /*//////////////////////////////////////////////////////////////
                                CONSTANTS
    //////////////////////////////////////////////////////////////*/
    
    /// @notice Fixed denomination: all UTXOs worth exactly 1000 satoshis
    uint256 public constant DENOMINATION = 1000;
    
    /*//////////////////////////////////////////////////////////////
                                STATE VARIABLES
    //////////////////////////////////////////////////////////////*/
    
    /// @notice Tracks all used commitments to prevent double-spending
    /// @dev commitment = keccak256(abi.encode(recipient_pubkey, randomness))
    mapping(bytes32 => bool) public commitments;
    
    /// @notice Total number of deposits for efficient user scanning
    uint256 public totalDeposits;
    
    /// @notice Tracks spent nullifiers to prevent double-spending
    /// @dev nullifier = keccak256(commitment)
    mapping(bytes32 => bool) public nullifiers;
    
    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/
    
    /// @notice Emitted when a new UTXO is deposited into the pool
    /// @param commitment The unique commitment hash for this deposit
    event Deposit(bytes32 indexed commitment);
    
    /// @notice Emitted when a UTXO is withdrawn from the pool
    /// @dev Recipient is public anyway since it's visible on blockchain
    /// @param nullifier The hash of the commitment being spent
    /// @param recipient The address receiving the funds (public on blockchain)
    event Withdrawal(bytes32 indexed nullifier, address indexed recipient);
    
    /// @notice Emitted when a UTXO is transferred within the pool (shielded)
    /// @param inputNullifier The hash of input commitment being spent
    /// @param outputCommitment The new commitment for recipient (shielded)
    event Transfer(bytes32 indexed inputNullifier, bytes32 indexed outputCommitment);
    
    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/
    
    error CommitmentAlreadyUsed();
    error NullifierAlreadySpent();
    error InvalidProof();
    error InsufficientFunds();
    error InvalidCommitment();
    error InvalidNullifier();
    
    /*//////////////////////////////////////////////////////////////
                            DEPOSIT FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @notice Deposit a Bitcoin UTXO into the privacy pool
     * @dev Anyone can call this (bridge, user, backend) - no restrictions needed
     * @param commitment The unique commitment hash = keccak256(abi.encode(recipient_pubkey, randomness))
     */
    function deposit(bytes32 commitment) external payable {
        if (commitment == bytes32(0)) revert InvalidCommitment();
        if (msg.value != DENOMINATION) revert InsufficientFunds();
        if (commitments[commitment]) revert CommitmentAlreadyUsed();
        
        // Mark commitment as used and increment total
        commitments[commitment] = true;
        totalDeposits++;
        
        emit Deposit(commitment);
    }
    
    /*//////////////////////////////////////////////////////////////
                            PRIVACY FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @notice Withdraw a UTXO from the privacy pool with ZK proof
     * @dev User proves they know a private key for a deposited commitment
     * @param nullifier Hash of the commitment being spent (prevents double-spend)
     * @param recipient Address to receive the funds
     * @param proof ZK proof from Noir circuit (placeholder for now)
     */
    function withdraw(
        bytes32 nullifier,
        address payable recipient,
        uint256[8] calldata proof  // TODO: Replace with actual Noir proof format
    ) external {
        if (nullifier == bytes32(0)) revert InvalidNullifier();
        if (nullifiers[nullifier]) revert NullifierAlreadySpent();
        if (recipient == address(0)) revert InvalidCommitment();
        
        // Verify ZK proof that user knows private key for a deposited commitment
        if (!verifyWithdrawProof(nullifier, recipient, proof)) {
            revert InvalidProof();
        }
        
        // Mark nullifier as spent (adds to spent list)
        nullifiers[nullifier] = true;
        
        // Transfer exactly 1000 sats worth
        if (address(this).balance < DENOMINATION) revert InsufficientFunds();
        recipient.transfer(DENOMINATION);
        
        emit Withdrawal(nullifier, recipient);
    }
    
    /**
     * @notice Transfer UTXO within the privacy pool (shielded transfer)
     * @dev User proves they can spend input UTXO and creates new output UTXO
     * @param inputNullifier Hash of input commitment being spent
     * @param outputCommitment New commitment for recipient
     * @param proof ZK proof proving: "I can spend input AND output goes to valid recipient"
     */
    function transfer(
        bytes32 inputNullifier,
        bytes32 outputCommitment,
        uint256[8] calldata proof
    ) external {
        if (inputNullifier == bytes32(0)) revert InvalidNullifier();
        if (nullifiers[inputNullifier]) revert NullifierAlreadySpent();
        if (outputCommitment == bytes32(0)) revert InvalidCommitment();
        if (commitments[outputCommitment]) revert CommitmentAlreadyUsed();
        
        // Verify ZK proof for shielded transfer
        if (!verifyTransferProof(inputNullifier, outputCommitment, proof)) {
            revert InvalidProof();
        }
        
        // Mark input nullifier as spent (adds to spent list)
        nullifiers[inputNullifier] = true;
        
        // Create new output commitment for recipient
        commitments[outputCommitment] = true;
        totalDeposits++;
        
        // Note: No external token transfer needed - stays within pool
        emit Transfer(inputNullifier, outputCommitment);
    }
    
    /*//////////////////////////////////////////////////////////////
                            PROOF VERIFICATION
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @notice Verify ZK proof for withdrawal (placeholder implementation)
     * @dev TODO: Integrate with actual Noir proof verification
     * @param nullifier The nullifier being spent
     * @param recipient The withdrawal recipient
     * @param proof The ZK proof array
     * @return True if proof is valid
     */
    function verifyWithdrawProof(
        bytes32 nullifier,
        address recipient,
        uint256[8] calldata proof
    ) internal pure returns (bool) {
        // Placeholder verification - always returns true for demo
        // TODO: Replace with actual Noir proof verification logic
        // Should verify: "I know private key for commitment that hashes to nullifier"
        return true;
    }
    
    /**
     * @notice Verify ZK proof for shielded transfer (placeholder implementation)
     * @dev TODO: Integrate with actual Noir proof verification
     * @param inputNullifier The input nullifier being spent
     * @param outputCommitment The output commitment being created
     * @param proof The ZK proof array
     * @return True if proof is valid
     */
    function verifyTransferProof(
        bytes32 inputNullifier,
        bytes32 outputCommitment,
        uint256[8] calldata proof
    ) internal pure returns (bool) {
        // Placeholder verification - always returns true for demo
        // TODO: Replace with actual Noir proof verification logic
        // Should verify: "I can spend input AND output commitment is valid"
        return true;
    }
    
    /*//////////////////////////////////////////////////////////////
                            VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @notice Check if a commitment exists in the pool
     * @param commitment The commitment hash to check
     * @return True if commitment has been deposited
     */
    function hasCommitment(bytes32 commitment) external view returns (bool) {
        return commitments[commitment];
    }
    
    /**
     * @notice Check if a nullifier has been spent
     * @param nullifier The nullifier to check
     * @return True if already spent
     */
    function isSpent(bytes32 nullifier) external view returns (bool) {
        return nullifiers[nullifier];
    }
}