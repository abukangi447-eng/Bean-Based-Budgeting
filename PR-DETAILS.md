## Overview

This PR introduces the core smart contract infrastructure for **Bean-Based-Budgeting**, a decentralized cloud cost management system built on Stacks blockchain using Clarity.

## Changes

### New Contracts

#### 1. **grind-size-rightsizer.clar** (392 lines)
Resource optimization contract that manages cloud compute instance rightsizing and autoscaling policies.

**Key Features:**
- Instance registration and lifecycle management
- Real-time utilization metric tracking (CPU, memory, network, disk I/O)
- Intelligent size recommendation engine with configurable thresholds
- Automated optimization history and audit trail
- Autoscaling policy configuration per instance
- Running average calculations for accurate sizing decisions

**Public Functions:**
- `register-instance` - Register new compute instances
- `record-utilization` - Record performance metrics
- `generate-recommendation` - Create optimization recommendations
- `apply-optimization` - Execute rightsizing changes
- `set-scaling-policy` - Configure autoscaling parameters
- `deactivate-instance` - Decommission instances

**Data Structures:**
- 4 instance size categories (small, medium, large, xlarge)
- Utilization thresholds at 30%, 60%, and 85%
- Comprehensive metrics tracking with historical data
- Confidence scoring based on sample size

#### 2. **receipt-roaster.clar** (503 lines)
Cost monitoring and alerting contract that tracks daily spending, calculates deltas, and triggers alerts.

**Key Features:**
- Service-based cost tracking across 5 categories (compute, storage, network, database, other)
- Day-over-day cost delta calculation with percentage changes
- Configurable alert thresholds with cooldown periods
- Severity-based alerting (info, warning, critical)
- Monthly budget tracking with status monitoring
- Alert acknowledgment system

**Public Functions:**
- `register-service` - Register cloud services for tracking
- `record-daily-cost` - Log daily spending
- `set-alert-config` - Configure alert parameters
- `set-budget` - Define monthly budgets
- `update-budget-spent` - Track budget consumption
- `acknowledge-alert` - Mark alerts as reviewed
- `generate-monthly-summary` - Create spending reports

**Alert System:**
- Automatic delta-based triggers
- Budget overrun detection
- Configurable cooldown to prevent alert spam
- Multi-severity classification

## Technical Details

### Architecture Decisions

**No Cross-Contract Dependencies**: Both contracts operate independently to minimize attack surface and simplify deployment.

**Precision Handling**: 
- Costs stored in microcents (1/1,000,000 dollar) for precision
- Percentages multiplied by 100 for integer-based calculations
- Integer-only arithmetic throughout

**Data Ownership**: Every resource is tied to a principal owner with proper authorization checks.

**Historical Data**: Block-height-based timestamps provide immutable audit trails.

### Testing

All contracts pass `clarinet check` with valid Clarity syntax. Test scaffolding created for both contracts.

### Security Considerations

- Owner-only functions protected with authorization assertions
- Input validation on all public functions
- No external dependencies or trait requirements
- Resource limits implicit through Stacks blockchain constraints

## Contract Statistics

| Contract | Lines | Functions | Data Maps | Read-Only |
|----------|-------|-----------|-----------|-----------|
| grind-size-rightsizer | 392 | 6 public, 4 private | 6 | 8 |
| receipt-roaster | 503 | 7 public, 4 private | 7 | 11 |

## Deployment Notes

1. Both contracts deploy independently
2. No initialization required beyond contract deployment
3. Contract owner set at deployment time via `tx-sender`
4. All thresholds and limits are compile-time constants

## Future Enhancements

- Cross-contract integration for unified cost-performance optimization
- Oracle integration for real-world cloud pricing data
- Advanced analytics with trend prediction
- Multi-tenant support with role-based access
- Batch operations for enterprise scale

## Testing Instructions

```bash
# Validate syntax
clarinet check

# Run test suite
clarinet test

# Deploy to devnet
clarinet integrate
```

## Related Issues

Implements core functionality for cloud cost optimization on-chain.

---

**Contract Verification**: ✅ Both contracts pass `clarinet check`  
**Line Count**: ✅ Both contracts exceed 150 lines  
**Syntax**: ✅ Valid Clarity with LF line endings  
**Dependencies**: ✅ No traits or cross-contract calls
