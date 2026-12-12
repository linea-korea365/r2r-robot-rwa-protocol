// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title RobotYieldVault (R2R-RWA Core Waterfall Contract)
 * @notice Automates revenue splitting between Robot OPEX (charging, maintenance, depreciation)
 *         and Net Yield distributed to RWA token holders based on Robot Capability Score (RCS).
 */
interface IERC20 {
    function transferFrom(address sender, address recipient, uint256 amount) external returns (bool);
    function transfer(address recipient, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

contract RobotYieldVault {
    IERC20 public immutable asset; // Settlement stablecoin (e.g., USDC on Linea)
    address public fleetOperator;
    address public opexTreasury;   // Wallet for automated charging & repair payments
    address public oracleVerifier; // ZK / TEE telemetry verifier

    uint256 public opexRatioBps;   // OPEX deduction in basis points (e.g., 3000 = 30%)
    uint256 public totalShares;
    uint256 public robotCapabilityScore; // RCS scale: 0 to 10000 (100.00)

    mapping(address => uint256) public sharesOf;

    event RevenueSettled(uint256 grossAmount, uint256 opexAllocated, uint256 netYieldAdded, uint256 rcsScore);
    event Invested(address indexed investor, uint256 assets, uint256 shares);
    event Redeemed(address indexed investor, uint256 assets, uint256 shares);
    event CapabilityScoreUpdated(uint256 oldScore, uint256 newScore);

    modifier onlyOracle() {
        require(msg.sender == oracleVerifier, "Caller is not authorized oracle");
        _;
    }

    constructor(
        address _asset,
        address _fleetOperator,
        address _opexTreasury,
        address _oracleVerifier,
        uint256 _opexRatioBps
    ) {
        require(_opexRatioBps <= 8000, "OPEX ratio cannot exceed 80%");
        asset = IERC20(_asset);
        fleetOperator = _fleetOperator;
        opexTreasury = _opexTreasury;
        oracleVerifier = _oracleVerifier;
        opexRatioBps = _opexRatioBps;
        robotCapabilityScore = 8500; // Initial baseline RCS: 85.00
    }

    /// @notice Investors or A2A agents deposit stablecoins to fund the robotic fleet
    function deposit(uint256 assets) external returns (uint256 shares) {
        require(assets > 0, "Zero deposit");
        uint256 totalAssets = asset.balanceOf(address(this));
        shares = (totalShares == 0 || totalAssets == 0)
            ? assets
            : (assets * totalShares) / totalAssets;

        require(asset.transferFrom(msg.sender, address(this), assets), "Transfer failed");
        totalShares += shares;
        sharesOf[msg.sender] += shares;

        emit Invested(msg.sender, assets, shares);
    }

    /// @notice R2R revenue settlement: deducts OPEX first, leaves net yield in vault
    function settleR2RRevenue(uint256 grossAmount) external {
        require(grossAmount > 0, "Zero revenue");
        require(asset.transferFrom(msg.sender, address(this), grossAmount), "Revenue transfer failed");

        uint256 opexAmount = (grossAmount * opexRatioBps) / 10000;
        uint256 netYield = grossAmount - opexAmount;

        if (opexAmount > 0) {
            require(asset.transfer(opexTreasury, opexAmount), "OPEX transfer failed");
        }

        emit RevenueSettled(grossAmount, opexAmount, netYield, robotCapabilityScore);
    }

    /// @notice Updates Robot Capability Score (RCS) from attested telemetry
    function updateCapabilityScore(uint256 newScore) external onlyOracle {
        require(newScore <= 10000, "Max score is 10000");
        uint256 oldScore = robotCapabilityScore;
        robotCapabilityScore = newScore;
        emit CapabilityScoreUpdated(oldScore, newScore);
    }

    /// @notice Investors or A2A agents redeem their principal + accumulated R2R yield
    function withdraw(uint256 shares) external returns (uint256 assets) {
        require(shares > 0 && sharesOf[msg.sender] >= shares, "Invalid share amount");
        uint256 totalAssets = asset.balanceOf(address(this));
        assets = (shares * totalAssets) / totalShares;

        sharesOf[msg.sender] -= shares;
        totalShares -= shares;
        require(asset.transfer(msg.sender, assets), "Withdraw transfer failed");

        emit Redeemed(msg.sender, assets, shares);
    }
}
