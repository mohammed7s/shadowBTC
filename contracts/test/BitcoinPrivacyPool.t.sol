// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "forge-std/Test.sol";
import "../src/BitcoinPrivacyPool.sol";

contract BitcoinPrivacyPoolTest is Test {
    BitcoinPrivacyPool pool;
    
    // Alice's Bitcoin pubkey (64 bytes)
    bytes constant ALICE_PUBKEY = hex"79be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798483ada7726a3c4655da4fbfc0e1108a8fd17b448a68554199c47d08ffb10d4b800";
    // Bob's Bitcoin pubkey (64 bytes)
    bytes constant BOB_PUBKEY = hex"c6047f9441ed7d6d3045406e95c07cd85c778e4b8cef3ca7abac09b95c709ee5e51e970159c23cc65c3a355c7f45c56b7c3b9e9e60b3e4e4c72b9d05f5e2b3800";
    
    // Test addresses
    address constant BOB = address(0x2);
    
    // Test randomness
    bytes32 constant RANDOMNESS = keccak256("test_randomness");
    
    function getValidProof() internal pure returns (uint256[8] memory) {
        return [uint256(1), 2, 3, 4, 5, 6, 7, 8];
    }
    
    function setUp() public {
        pool = new BitcoinPrivacyPool();
        vm.deal(address(this), 10 ether);
        vm.deal(BOB, 1 ether);
    }
    
    function testAliceSendsToBob() public {
        // 1. Alice deposits for Bob
        bytes32 commitment = keccak256(abi.encode(BOB_PUBKEY, RANDOMNESS));
        pool.deposit{value: 1000}(commitment);
        
        // Verify deposit
        assertTrue(pool.hasCommitment(commitment));
        assertEq(pool.totalDeposits(), 1);
        assertEq(address(pool).balance, 1000);
        
        // 2. Bob withdraws to his own address
        bytes32 nullifier = keccak256(abi.encode(commitment));
        uint256 bobInitialBalance = BOB.balance;
        
        pool.withdraw(nullifier, payable(BOB), getValidProof());
        
        // Verify withdrawal
        assertEq(BOB.balance, bobInitialBalance + 1000);
        assertTrue(pool.isSpent(nullifier));
        assertEq(address(pool).balance, 0);
    }
}