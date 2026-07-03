//SDPX-License-Identifier: MIT

pragma solidity ^0.8.24;

import { IERC20, SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { MerkleProof } from "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import { EIP712 } from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import { ECDSA } from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

contract MerkleAirdrop is EIP712 {
    //Purpose:
    //1. Manage a lsit of addresses and corressponding token amounts eligible for the airdrop.
    //2. Provide a mecahnism for eligible users to claim their allocated tokens.

    using SafeERC20 for IERC20; 

    bytes32 private immutable i_merkleRoot;
    IERC20 private immutable i_airdropToken;
    mapping(address claimant => bool) private s_hasClaimed;

    bytes32 private constant MESSAGE_TYPEHASH = 0x810786b83997ad50983567660c1d9050f79500bb7c2470579e75690d45184163;

    struct AirdropClaim {
        address account;
        uint256 amount;
    }

    error MerkleAirdrop_InvalidProof();
    error MerkleAirdrop_AlreadyClaimed();
    error MerkleAirdrop_InvalidSignature();


    event Claim(address indexed account, uint256 amount);

    constructor(bytes32 merkleRoot, IERC20 airdropToken) EIP712("MerkleAirdrop", "1") {
        i_merkleRoot = merkleRoot;
        i_airdropToken = airdropToken;
    }


    function claim(address account, uint256 amount, bytes32[] calldata merkleProof, bytes calldata signature) external {
        if(s_hasClaimed[account]) {
            revert MerkleAirdrop_AlreadyClaimed();
        }

        // New signature check
        // Construct the digest the user should have signed
        bytes32 digest = getMessage(account, amount);
        // verify the signature
        if(!_isValidSignature(account, digest, signature)) {
            revert MerkleAirdrop_InvalidSignature();
        }
        
        //1. Calculate the leaf node hash
        // This implementation double-hashes the abi.encoded data
        // Consistency between offchain leaf generation and onchain verification is paramaount.
        bytes32 leaf = keccak256(bytes.concat(keccak256(abi.encode(account, amount))));
        
        s_hasClaimed[account] = true;

        //2. Verify the Merkle Proof
        if(!MerkleProof.verify(merkleProof, i_merkleRoot, leaf)){
            revert MerkleAirdrop_InvalidProof();
        }

        //3. Emit event
        emit Claim(account, amount);

        //4. Transfer tokens
        i_airdropToken.safeTransfer(account, amount);
    }


    function getMerkleRoot() external view returns (bytes32) {
        return i_merkleRoot;
    }

    function  getAirdropToken() external view returns (IERC20) {
        return i_airdropToken;
    }

    //Function to compute the EIP712 digest
    function getMessage(address account, uint256 amount) public view returns (bytes32) {
        //1. Hash the struct instance according to EIP712 struct hasjing rules
        bytes32 structHash = keccak256(abi.encode(MESSAGE_TYPEHASH, AirdropClaim({account: account, amount: amount})));
        return _hashTypedDataV4(structHash);
    }

    function _isValidSignature(address expectedSigner, bytes32 digest, bytes calldata signature) internal pure returns (bool) {
        // attempt to recover the signer address from the digest and signature bytes
        (address actualSigner, ECDSA.RecoverError error, ) = ECDSA.tryRecover(digest, signature);

        // Check 2 things:
        // 1. recovery was successful
        // 2. the recovered signer matches the expected signer
        return error == ECDSA.RecoverError.NoError && actualSigner == expectedSigner;
    }
}