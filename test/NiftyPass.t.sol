// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import {NiftyPass} from "../src/NiftyPass.sol";
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";

contract MockERC721 is ERC721 {
    constructor() ERC721("MockToken", "MTK") {}

    function mint(address to, uint256 tokenId) external {
        _mint(to, tokenId);
    }
}

contract NiftyPassTest is Test {
    event RulesetCreated(uint256 indexed rulesetId, address owner);
    event RulesetRemoved(uint256 indexed rulesetId);
    event RuleAdded(
        uint256 indexed rulesetId,
        uint256 ruleIndex,
        NiftyPass.RuleType ruleType,
        address erc721Contract,
        uint256[] params
    );
    event RuleRemoved(uint256 indexed rulesetId, uint256 ruleIndex);

    NiftyPass internal niftyPass;
    MockERC721 internal mockNFT;

    address internal rulesetOwner = makeAddr("rulesetOwner");
    address internal newRulesetOwner = makeAddr("newRulesetOwner");
    address internal user = makeAddr("user");
    address internal otherUser = makeAddr("otherUser");

    function setUp() public {
        vm.prank(rulesetOwner);
        niftyPass = new NiftyPass(rulesetOwner);
        mockNFT = new MockERC721();
    }

    function _createRuleset() internal returns (uint256 rulesetId) {
        vm.prank(rulesetOwner);
        rulesetId = niftyPass.createRuleset();
    }

    function testCreateRulesetMintsAdminNFTAndEmitsEvent() public {
        vm.expectEmit(true, true, true, true);
        emit RulesetCreated(1, rulesetOwner);

        vm.prank(rulesetOwner);
        uint256 rulesetId = niftyPass.createRuleset();

        assertEq(rulesetId, 1);
        assertEq(niftyPass.ownerOf(rulesetId), rulesetOwner);
        assertEq(niftyPass.getRulesetCount(), 1);
    }

    function testCreateMultipleRulesetsAndDeleteTracksCount() public {
        uint256 first = _createRuleset();
        uint256 second = _createRuleset();
        assertEq(first, 1);
        assertEq(second, 2);
        assertEq(niftyPass.getRulesetCount(), 2);

        vm.prank(rulesetOwner);
        niftyPass.removeRuleset(first);

        assertEq(niftyPass.getRulesetCount(), 1);
    }

    function testRemoveRulesetDeactivatesRuleset() public {
        uint256 rulesetId = _createRuleset();

        vm.expectEmit(true, true, true, true);
        emit RulesetRemoved(rulesetId);

        vm.prank(rulesetOwner);
        niftyPass.removeRuleset(rulesetId);

        vm.expectRevert(bytes("Ruleset does not exist"));
        niftyPass.getRulesetRules(rulesetId);

        vm.expectRevert(bytes("Ruleset does not exist"));
        niftyPass.checkRuleset(rulesetId, user);
    }

    function testOnlyRulesetOwnerCanModifyRuleset() public {
        uint256 rulesetId = _createRuleset();
        uint256[] memory params = new uint256[](1);
        params[0] = 1;

        vm.expectRevert(bytes("Not the owner of this ruleset"));
        vm.prank(otherUser);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCount, address(mockNFT), params);

        vm.expectRevert(bytes("Not the owner of this ruleset"));
        vm.prank(otherUser);
        niftyPass.removeRuleset(rulesetId);

        vm.expectRevert(bytes("Not the owner of this ruleset"));
        vm.prank(otherUser);
        niftyPass.removeRule(rulesetId, 0);
    }

    function testRulesetControlTransfersWithNFT() public {
        uint256 rulesetId = _createRuleset();

        vm.prank(rulesetOwner);
        niftyPass.transferFrom(rulesetOwner, newRulesetOwner, rulesetId);

        uint256[] memory params = new uint256[](1);
        params[0] = 1;

        vm.prank(newRulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCount, address(mockNFT), params);

        vm.expectRevert(bytes("Not the owner of this ruleset"));
        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCount, address(mockNFT), params);
    }

    function testAddAndReadRule() public {
        uint256 rulesetId = _createRuleset();

        uint256[] memory params = new uint256[](1);
        params[0] = 2;

        vm.expectEmit(true, true, true, true);
        emit RuleAdded(rulesetId, 0, NiftyPass.RuleType.OwnsCount, address(mockNFT), params);

        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCount, address(mockNFT), params);

        NiftyPass.Rule[] memory rules = niftyPass.getRulesetRules(rulesetId);
        assertEq(rules.length, 1);
        assertEq(uint256(rules[0].ruleType), uint256(NiftyPass.RuleType.OwnsCount));
        assertEq(rules[0].erc721Contract, address(mockNFT));
        assertEq(rules[0].params.length, 1);
        assertEq(rules[0].params[0], 2);
    }

    function testRemoveRuleSwapsWithLastRule() public {
        uint256 rulesetId = _createRuleset();

        uint256[] memory countParams = new uint256[](1);
        countParams[0] = 1;
        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCount, address(mockNFT), countParams);

        uint256[] memory idParams = new uint256[](1);
        idParams[0] = 42;
        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsId, address(mockNFT), idParams);

        vm.expectEmit(true, true, true, true);
        emit RuleRemoved(rulesetId, 0);

        vm.prank(rulesetOwner);
        niftyPass.removeRule(rulesetId, 0);

        NiftyPass.Rule[] memory rules = niftyPass.getRulesetRules(rulesetId);
        assertEq(rules.length, 1);
        assertEq(uint256(rules[0].ruleType), uint256(NiftyPass.RuleType.OwnsId));
        assertEq(rules[0].params[0], 42);
    }

    function testRemoveRuleRevertsForInvalidIndex() public {
        uint256 rulesetId = _createRuleset();

        vm.expectRevert(bytes("Rule does not exist"));
        vm.prank(rulesetOwner);
        niftyPass.removeRule(rulesetId, 0);
    }

    function testCheckRulesetOwnsCount() public {
        uint256 rulesetId = _createRuleset();
        uint256[] memory params = new uint256[](1);
        params[0] = 2;

        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCount, address(mockNFT), params);

        mockNFT.mint(user, 1);
        assertFalse(niftyPass.checkRuleset(rulesetId, user));

        mockNFT.mint(user, 2);
        assertTrue(niftyPass.checkRuleset(rulesetId, user));
    }

    function testCheckRulesetOwnsId() public {
        uint256 rulesetId = _createRuleset();
        uint256[] memory params = new uint256[](1);
        params[0] = 7;

        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsId, address(mockNFT), params);

        mockNFT.mint(user, 1);
        assertFalse(niftyPass.checkRuleset(rulesetId, user));

        mockNFT.mint(user, 7);
        assertTrue(niftyPass.checkRuleset(rulesetId, user));
    }

    function testCheckRulesetOwnsCountOf() public {
        uint256 rulesetId = _createRuleset();
        uint256[] memory params = new uint256[](4);
        params[0] = 2;
        params[1] = 10;
        params[2] = 11;
        params[3] = 12;

        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCountOf, address(mockNFT), params);

        mockNFT.mint(user, 10);
        assertFalse(niftyPass.checkRuleset(rulesetId, user));

        mockNFT.mint(user, 12);
        assertTrue(niftyPass.checkRuleset(rulesetId, user));
    }

    function testCheckRulesetOwnsCountOfInvalidParamsReverts() public {
        uint256 rulesetId = _createRuleset();
        uint256[] memory params = new uint256[](1);
        params[0] = 1;

        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCountOf, address(mockNFT), params);

        mockNFT.mint(user, 999);

        vm.expectRevert(bytes("Invalid params for OwnsCountOf"));
        niftyPass.checkRuleset(rulesetId, user);
    }

    function testCheckRulesetRequiresAllRules() public {
        uint256 rulesetId = _createRuleset();

        uint256[] memory countParams = new uint256[](1);
        countParams[0] = 2;
        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsCount, address(mockNFT), countParams);

        uint256[] memory idParams = new uint256[](1);
        idParams[0] = 50;
        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsId, address(mockNFT), idParams);

        mockNFT.mint(user, 1);
        mockNFT.mint(user, 2);
        assertFalse(niftyPass.checkRuleset(rulesetId, user));

        mockNFT.mint(user, 50);
        assertTrue(niftyPass.checkRuleset(rulesetId, user));
    }

    function testCheckRulesetReturnsFalseWhenUserHasNoNFTBalance() public {
        uint256 rulesetId = _createRuleset();
        uint256[] memory params = new uint256[](1);
        params[0] = 1;

        vm.prank(rulesetOwner);
        niftyPass.addRule(rulesetId, NiftyPass.RuleType.OwnsId, address(mockNFT), params);

        assertFalse(niftyPass.checkRuleset(rulesetId, user));
    }
}
