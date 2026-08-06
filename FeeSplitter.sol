// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Basis Point Fee Splitter
/// @author Tessa Wallace
/// @notice Splits incoming value across recipients using fixed basis-point shares.
/// @dev The share table must sum to 10_000. Transfers use call so EOAs and contracts can receive.
contract FeeSplitter {
    uint16 public constant BASIS_POINTS = 10_000;

    address public owner;

    address payable[] private _recipients;
    uint16[] private _shares;

    uint256 public totalDistributed;
    uint256 public distributionCount;

    bool private _entered;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event RecipientsConfigured(address indexed operator, uint256 recipientCount, uint256 totalShares);
    event ShareUpdated(address indexed recipient, uint16 previousShare, uint16 newShare);
    event Distribution(address indexed operator, uint256 totalAmount, uint256 recipientCount);
    event Payout(address indexed recipient, uint256 amount, uint16 share);
    event DustSwept(address indexed recipient, uint256 amount);

    error NotOwner(address caller);
    error ZeroAddress();
    error EmptyRecipients();
    error LengthMismatch(uint256 recipientsLength, uint256 sharesLength);
    error InvalidShareTotal(uint256 provided, uint256 expected);
    error DuplicateRecipient(address recipient);
    error RecipientNotFound(address recipient);
    error NoValue();
    error NoRecipients();
    error TransferFailed(address recipient, uint256 amount);
    error Reentrancy();

    modifier onlyOwner() {
        if (msg.sender != owner) {
            revert NotOwner(msg.sender);
        }
        _;
    }

    modifier nonReentrant() {
        if (_entered) {
            revert Reentrancy();
        }
        _entered = true;
        _;
        _entered = false;
    }

    constructor(address payable[] memory recipients_, uint16[] memory shares_) {
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
        _setRecipients(recipients_, shares_);
    }

    receive() external payable {
        split();
    }

    /// @notice Splits msg.value according to the current share table.
    /// @dev Any rounding dust is assigned to the final recipient.
    function split() public payable nonReentrant {
        uint256 amount = msg.value;
        if (amount == 0) {
            revert NoValue();
        }

        uint256 len = _recipients.length;
        if (len == 0) {
            revert NoRecipients();
        }

        uint256 distributed;
        for (uint256 i = 0; i < len; i++) {
            uint256 payout = (amount * _shares[i]) / BASIS_POINTS;
            if (payout == 0) {
                continue;
            }
            address payable recipient = _recipients[i];
            _send(recipient, payout);
            distributed += payout;
            emit Payout(recipient, payout, _shares[i]);
        }

        uint256 dust = amount - distributed;
        if (dust > 0) {
            address payable last = _recipients[len - 1];
            _send(last, dust);
            emit DustSwept(last, dust);
        }

        totalDistributed += amount;
        distributionCount += 1;
        emit Distribution(msg.sender, amount, len);
    }

    /// @notice Replaces the recipient table and validates the share total.
    /// @param recipients_ Recipient addresses in payout order.
    /// @param shares_ Basis-point shares that must sum to 10_000.
    function configureRecipients(address payable[] calldata recipients_, uint16[] calldata shares_)
        external
        onlyOwner
    {
        _setRecipients(recipients_, shares_);
    }

    /// @notice Updates one recipient share while keeping the total at 10_000.
    /// @param recipient Recipient whose share should change.
    /// @param newShare Replacement basis-point share.
    function updateShare(address payable recipient, uint16 newShare) external onlyOwner {
        if (recipient == address(0)) {
            revert ZeroAddress();
        }

        uint256 len = _recipients.length;
        for (uint256 i = 0; i < len; i++) {
            if (_recipients[i] != recipient) {
                continue;
            }

            uint16 previous = _shares[i];
            uint256 currentTotal = _totalShares();
            uint256 updatedTotal = currentTotal - previous + newShare;
            if (updatedTotal != BASIS_POINTS) {
                revert InvalidShareTotal(updatedTotal, BASIS_POINTS);
            }

            _shares[i] = newShare;
            emit ShareUpdated(recipient, previous, newShare);
            emit RecipientsConfigured(msg.sender, len, updatedTotal);
            return;
        }

        revert RecipientNotFound(recipient);
    }

    /// @notice Transfers contract ownership.
    /// @param newOwner Address that can configure recipients.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) {
            revert ZeroAddress();
        }
        address previous = owner;
        owner = newOwner;
        emit OwnershipTransferred(previous, newOwner);
    }

    /// @notice Returns the current recipient table and shares.
    /// @return recipients_ Recipient addresses in payout order.
    /// @return shares_ Basis-point shares aligned with recipients_.
    function shares() external view returns (address[] memory recipients_, uint16[] memory shares_) {
        uint256 len = _recipients.length;
        recipients_ = new address[](len);
        shares_ = new uint16[](len);
        for (uint256 i = 0; i < len; i++) {
            recipients_[i] = _recipients[i];
            shares_[i] = _shares[i];
        }
    }

    /// @notice Previews payouts for an amount without transferring value.
    /// @param amount Value to split in wei.
    /// @return recipients_ Recipient addresses in payout order.
    /// @return payouts_ Payout amounts including dust on the final recipient.
    function previewSplit(uint256 amount)
        external
        view
        returns (address[] memory recipients_, uint256[] memory payouts_)
    {
        uint256 len = _recipients.length;
        recipients_ = new address[](len);
        payouts_ = new uint256[](len);
        uint256 distributed;
        for (uint256 i = 0; i < len; i++) {
            recipients_[i] = _recipients[i];
            payouts_[i] = (amount * _shares[i]) / BASIS_POINTS;
            distributed += payouts_[i];
        }
        if (len > 0 && amount > distributed) {
            payouts_[len - 1] += amount - distributed;
        }
    }

    /// @notice Returns the number of configured recipients.
    function recipientCount() external view returns (uint256) {
        return _recipients.length;
    }

    function _setRecipients(address payable[] memory recipients_, uint16[] memory shares_) internal {
        uint256 len = recipients_.length;
        if (len == 0) {
            revert EmptyRecipients();
        }
        if (len != shares_.length) {
            revert LengthMismatch(len, shares_.length);
        }

        delete _recipients;
        delete _shares;

        uint256 total;
        for (uint256 i = 0; i < len; i++) {
            address payable recipient = recipients_[i];
            if (recipient == address(0)) {
                revert ZeroAddress();
            }
            for (uint256 j = 0; j < i; j++) {
                if (_recipients[j] == recipient) {
                    revert DuplicateRecipient(recipient);
                }
            }
            _recipients.push(recipient);
            _shares.push(shares_[i]);
            total += shares_[i];
        }

        if (total != BASIS_POINTS) {
            revert InvalidShareTotal(total, BASIS_POINTS);
        }

        emit RecipientsConfigured(msg.sender, len, total);
    }

    function _totalShares() internal view returns (uint256 total) {
        for (uint256 i = 0; i < _shares.length; i++) {
            total += _shares[i];
        }
    }

    function _send(address payable recipient, uint256 amount) internal {
        (bool ok, ) = recipient.call{value: amount}("");
        if (!ok) {
            revert TransferFailed(recipient, amount);
        }
    }
}
