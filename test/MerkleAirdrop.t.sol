//SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import { Test, console } from "forge-std/Test.sol";
import { MerkleAirdrop } from "../src/MerkleAirdrop.sol";
import { BagelToken } from "../src/BagelToken.sol";
import { Merkle } from "murky/src/Merkle.sol";


contract MerkleAirdropTest is Test {
    MerkleAirdrop public airdrop;
    BagelToken public token;
    Merkle public merkle;

    bytes32 public ROOT;
    uint256 public AMOUNT_TO_CLAIM = 25 * 1e18;
    uint256 public AMOUNT_TO_SEND; // total tokens to fund the airdrop contract

    // User-specific data
    address user;
    uint256 userPrivkey; // Private key for the user to sign messages
    address public gasPayer; // The address that pays gas for the claim transaction

    bytes32[] public PROOF;

    function setUp() public {
        // 1. Deploy ERC20 token
        token = new BagelToken();

        // 2. Generate deterministic test users
        (user, userPrivkey) = makeAddrAndKey("testUser");
        address userTwo = makeAddr("userTwo");
        address userThree = makeAddr("userThree");
        address userFour = makeAddr("userFour");
        gasPayer = makeAddr("gasPayer");

        // 3. Build the Merkle tree using the same leaf formula as the contract
        merkle = new Merkle();
        bytes32[] memory leaves = new bytes32[](4);
        leaves[0] = _makeLeaf(user, AMOUNT_TO_CLAIM);
        leaves[1] = _makeLeaf(userTwo, AMOUNT_TO_CLAIM);
        leaves[2] = _makeLeaf(userThree, AMOUNT_TO_CLAIM);
        leaves[3] = _makeLeaf(userFour, AMOUNT_TO_CLAIM);

        ROOT = merkle.getRoot(leaves);
        PROOF = merkle.getProof(leaves, 0);

        // 4. deploy the Merkle Airdrop contract
        airdrop = new MerkleAirdrop(ROOT, token);

        // 5. Fund the Airdrop Contract
        AMOUNT_TO_SEND = AMOUNT_TO_CLAIM * 4;
        token.mint(address(this), AMOUNT_TO_SEND);
        token.transfer(address(airdrop), AMOUNT_TO_SEND);
    }

    function _makeLeaf(address account, uint256 amount) internal pure returns (bytes32) {
        return keccak256(bytes.concat(keccak256(abi.encode(account, amount))));
    }

    function testUsersCanClaim() public {
        // 1. Get the user's starting token balance
        uint256 startingBalance = token.balanceOf(user);

        // 2. Generate the off-chain signature expected by the contract
        bytes32 digest = airdrop.getMessage(user, AMOUNT_TO_CLAIM);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(userPrivkey, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        // 3. Simulate the claim transaction from a separate gas payer
        vm.prank(gasPayer);

        // 4. Call the claim function on the airdrop contract
        airdrop.claim(user, AMOUNT_TO_CLAIM, PROOF, signature);

        // 5. Get the user's ending balance
        uint256 endingBalance = token.balanceOf(user);

        console.log("User's ending balance", endingBalance);

        // 6. Assert the balance increased by the expected claim amount
        assertEq(endingBalance - startingBalance, AMOUNT_TO_CLAIM, "User didnt receive the correct amount of tokens");
    }
    
}