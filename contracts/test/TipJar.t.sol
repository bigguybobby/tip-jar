// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/TipJar.sol";

contract TipJarTest is Test {
    TipJar tj;
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address charlie = makeAddr("charlie");
    address admin;

    function setUp() public {
        admin = address(this);
        tj = new TipJar();
        vm.deal(alice, 100 ether);
        vm.deal(bob, 100 ether);
    }

    // ─── Tip ─────────────────────────────────────────────────────────
    function test_tip() public {
        vm.prank(alice);
        tj.tip{value: 1 ether}("Great work!");
        assertEq(tj.totalTips(), 1 ether);
        assertEq(tj.tipCount(), 1);
        assertEq(tj.tipperTotal(alice), 1 ether);
    }

    function test_tip_multiple() public {
        vm.prank(alice);
        tj.tip{value: 1 ether}("tip 1");
        vm.prank(bob);
        tj.tip{value: 2 ether}("tip 2");
        assertEq(tj.totalTips(), 3 ether);
        assertEq(tj.tipCount(), 2);
    }

    function test_tip_zero() public {
        vm.prank(alice);
        vm.expectRevert(bytes("zero tip"));
        tj.tip("");
    }

    function test_tip_viaReceive() public {
        vm.prank(alice);
        (bool ok,) = address(tj).call{value: 0.5 ether}("");
        assertTrue(ok);
        assertEq(tj.tipCount(), 1);
        assertEq(tj.totalTips(), 0.5 ether);
    }

    // ─── Withdraw (no splits) ────────────────────────────────────────
    function test_withdraw() public {
        vm.prank(alice);
        tj.tip{value: 5 ether}("here you go");
        uint256 bal = admin.balance;
        tj.withdraw();
        assertEq(admin.balance, bal + 5 ether);
        assertEq(tj.pendingBalance(), 0);
    }

    function test_withdraw_noBalance() public {
        vm.expectRevert(bytes("no balance"));
        tj.withdraw();
    }

    function test_withdraw_notOwner() public {
        vm.prank(alice);
        tj.tip{value: 1 ether}("x");
        vm.prank(alice);
        vm.expectRevert(bytes("not owner"));
        tj.withdraw();
    }

    // ─── Withdraw with splits ────────────────────────────────────────
    function test_withdraw_splits() public {
        address[] memory r = new address[](2);
        uint256[] memory s = new uint256[](2);
        r[0] = bob; r[1] = charlie;
        s[0] = 7000; s[1] = 3000; // 70/30
        tj.setSplits(r, s);

        vm.prank(alice);
        tj.tip{value: 10 ether}("split this");
        tj.withdraw();
        assertEq(bob.balance, 107 ether); // 100 + 7
        assertEq(charlie.balance, 3 ether);
    }

    // ─── Set Splits ──────────────────────────────────────────────────
    function test_setSplits() public {
        address[] memory r = new address[](1);
        uint256[] memory s = new uint256[](1);
        r[0] = bob; s[0] = 10000;
        tj.setSplits(r, s);
        assertEq(tj.splitCount(), 1);
    }

    function test_setSplits_mismatch() public {
        address[] memory r = new address[](1);
        uint256[] memory s = new uint256[](2);
        vm.expectRevert(bytes("length mismatch"));
        tj.setSplits(r, s);
    }

    function test_setSplits_zeroAddr() public {
        address[] memory r = new address[](1);
        uint256[] memory s = new uint256[](1);
        r[0] = address(0); s[0] = 10000;
        vm.expectRevert(bytes("zero address"));
        tj.setSplits(r, s);
    }

    function test_setSplits_zeroShare() public {
        address[] memory r = new address[](1);
        uint256[] memory s = new uint256[](1);
        r[0] = bob; s[0] = 0;
        vm.expectRevert(bytes("zero share"));
        tj.setSplits(r, s);
    }

    function test_setSplits_wrongSum() public {
        address[] memory r = new address[](1);
        uint256[] memory s = new uint256[](1);
        r[0] = bob; s[0] = 5000;
        vm.expectRevert(bytes("shares must sum to 10000"));
        tj.setSplits(r, s);
    }

    function test_clearSplits() public {
        address[] memory r = new address[](1);
        uint256[] memory s = new uint256[](1);
        r[0] = bob; s[0] = 10000;
        tj.setSplits(r, s);
        tj.clearSplits();
        assertEq(tj.splitCount(), 0);
    }

    // ─── Views ───────────────────────────────────────────────────────
    function test_getTip() public {
        vm.prank(alice);
        tj.tip{value: 1 ether}("hello");
        (address tipper, uint256 amount, string memory msg_, uint256 ts) = tj.getTip(0);
        assertEq(tipper, alice);
        assertEq(amount, 1 ether);
        assertEq(msg_, "hello");
        assertTrue(ts > 0);
    }

    receive() external payable {}
}
