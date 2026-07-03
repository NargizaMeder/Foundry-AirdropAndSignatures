// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Script } from "forge-std/Script.sol";
import { MerkleAirdrop } from "../src/MerkleAirdrop.sol";
import { BagelToken } from "../src/BagelToken.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract DeployMerkleAirdrop is Script {
    bytes32 private s_merkleRoot = 0x47d94c58e37b1205fdb7bc6bccd046cf1907b9de3b7fb083f363c8ebfb000000;
    uint256 private s_amountToTransfer = 4 * 25 * 1e18; // 4 users, 25 tokens each

    function run() external returns (MerkleAirdrop, BagelToken) {
        return deployMerkleAirdrop();
    }

    function deployMerkleAirdrop() public returns (MerkleAirdrop, BagelToken) {
        vm.startBroadcast();

        BagelToken token = new BagelToken();
        MerkleAirdrop airdrop = new MerkleAirdrop(s_merkleRoot, IERC20(address(token)));


        //Mint tokens to the deployer (owner of the token contract by default)
        token.mint(token.owner(), s_amountToTransfer);
        //Transfer tokens from the deployer to the airdrop contract
        token.transfer(address(airdrop), s_amountToTransfer);

        vm.stopBroadcast();
        return (airdrop, token);
    }
}
