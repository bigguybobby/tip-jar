// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title TipJar — On-chain tipping with messages, splits, and leaderboard
contract TipJar {
    struct Tip {
        address tipper;
        uint256 amount;
        string message;
        uint256 timestamp;
    }

    address public owner;
    uint256 public totalTips;
    uint256 public tipCount;
    mapping(uint256 => Tip) public tips;
    mapping(address => uint256) public tipperTotal;

    address[] public splitRecipients;
    uint256[] public splitShares; // bps, must sum to 10000
    uint256 public pendingBalance;

    event TipReceived(uint256 indexed id, address indexed tipper, uint256 amount, string message);
    event Withdrawn(address indexed to, uint256 amount);
    event SplitsSet(address[] recipients, uint256[] shares);

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }

    constructor() {
        owner = msg.sender;
    }

    function tip(string calldata _message) external payable {
        require(msg.value > 0, "zero tip");

        uint256 id = tipCount++;
        tips[id] = Tip(msg.sender, msg.value, _message, block.timestamp);
        tipperTotal[msg.sender] += msg.value;
        totalTips += msg.value;
        pendingBalance += msg.value;

        emit TipReceived(id, msg.sender, msg.value, _message);
    }

    function withdraw() external onlyOwner {
        uint256 bal = pendingBalance;
        require(bal > 0, "no balance");
        pendingBalance = 0;

        if (splitRecipients.length == 0) {
            (bool ok,) = owner.call{value: bal}("");
            require(ok, "transfer failed");
            emit Withdrawn(owner, bal);
        } else {
            for (uint256 i; i < splitRecipients.length; i++) {
                uint256 share = (bal * splitShares[i]) / 10000;
                if (share > 0) {
                    (bool ok,) = splitRecipients[i].call{value: share}("");
                    require(ok, "transfer failed");
                    emit Withdrawn(splitRecipients[i], share);
                }
            }
        }
    }

    function setSplits(address[] calldata _recipients, uint256[] calldata _shares) external onlyOwner {
        require(_recipients.length == _shares.length, "length mismatch");
        uint256 total;
        for (uint256 i; i < _shares.length; i++) {
            require(_recipients[i] != address(0), "zero address");
            require(_shares[i] > 0, "zero share");
            total += _shares[i];
        }
        require(total == 10000 || _recipients.length == 0, "shares must sum to 10000");

        splitRecipients = _recipients;
        splitShares = _shares;
        emit SplitsSet(_recipients, _shares);
    }

    function clearSplits() external onlyOwner {
        delete splitRecipients;
        delete splitShares;
    }

    function getTip(uint256 _id) external view returns (address tipper, uint256 amount, string memory message, uint256 timestamp) {
        Tip storage t = tips[_id];
        return (t.tipper, t.amount, t.message, t.timestamp);
    }

    function splitCount() external view returns (uint256) {
        return splitRecipients.length;
    }

    receive() external payable {
        tipperTotal[msg.sender] += msg.value;
        totalTips += msg.value;
        pendingBalance += msg.value;
        uint256 id = tipCount++;
        tips[id] = Tip(msg.sender, msg.value, "", block.timestamp);
        emit TipReceived(id, msg.sender, msg.value, "");
    }
}
