# Bean-Based-Budgeting

**Cost controls brewed to your cloud spend palate.**

## Overview

Bean-Based-Budgeting is a smart contract system built on the Stacks blockchain using Clarity. This decentralized solution provides sophisticated cost management and optimization tools for cloud infrastructure, combining real-time monitoring with automated resource optimization.

## System Architecture

The system consists of two core smart contracts that work together to provide comprehensive cost control:

### 1. Grind-Size-Rightsizer
**Tunes instance shapes and autoscaling with utilization**

This contract manages resource optimization by:
- Tracking compute instance utilization metrics
- Automatically adjusting instance sizes based on usage patterns
- Managing autoscaling policies and thresholds
- Recording optimization recommendations and actions
- Providing historical data for capacity planning

### 2. Receipt-Roaster
**Toasts daily cost deltas and sends rich aroma alerts**

This contract handles cost monitoring and alerting:
- Tracking daily cloud spending across services
- Calculating cost deltas and trends
- Managing alert thresholds and notification preferences
- Recording cost anomalies and spikes
- Generating spending reports and analytics

## Key Features

- **Decentralized Cost Management**: All cost data and optimization logic stored on-chain
- **Transparent Operations**: Immutable record of all cost optimizations and alerts
- **Automated Resource Tuning**: Smart recommendations based on historical utilization
- **Real-Time Alerts**: Proactive notifications for cost anomalies
- **Data Sovereignty**: Users maintain full control over their cost data
- **Audit Trail**: Complete history of all cost-related decisions

## Technology Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet Test Suite

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Git

### Installation

```bash
git clone https://github.com/abukangi447-eng/Bean-Based-Budgeting.git
cd Bean-Based-Budgeting
```

### Running Tests

```bash
clarinet test
```

### Checking Contracts

```bash
clarinet check
```

## Contract Interactions

### Grind-Size-Rightsizer

**Record Instance Utilization**
```clarity
(contract-call? .grind-size-rightsizer record-utilization instance-id cpu-usage memory-usage)
```

**Get Optimization Recommendation**
```clarity
(contract-call? .grind-size-rightsizer get-recommendation instance-id)
```

### Receipt-Roaster

**Record Daily Cost**
```clarity
(contract-call? .receipt-roaster record-cost service-name amount)
```

**Set Alert Threshold**
```clarity
(contract-call? .receipt-roaster set-threshold threshold-amount)
```

## Use Cases

1. **Cloud Cost Optimization**: Automatically right-size cloud resources based on actual usage
2. **Budget Management**: Track spending against budgets with real-time alerts
3. **Cost Attribution**: Associate costs with specific projects or teams
4. **Capacity Planning**: Use historical data to forecast future resource needs
5. **Compliance**: Maintain immutable audit trail of cost decisions

## Security Considerations

- All contract functions implement proper authorization checks
- Owner-only administrative functions are protected
- Input validation prevents invalid data entry
- No cross-contract dependencies minimize attack surface

## Development

### Project Structure

```
Bean-Based-Budgeting/
├── contracts/
│   ├── grind-size-rightsizer.clar
│   └── receipt-roaster.clar
├── tests/
├── settings/
├── Clarinet.toml
├── package.json
└── README.md
```

### Contributing

This is a demonstration project. For production use, please conduct thorough security audits.

## Roadmap

- [ ] Enhanced analytics and reporting features
- [ ] Multi-cloud provider support
- [ ] Integration with cloud provider APIs via oracles
- [ ] Machine learning-based cost predictions
- [ ] Dashboard for visualization

## License

MIT License

## Contact

- GitHub: [@abukangi447-eng](https://github.com/abukangi447-eng)
- Project Link: [Bean-Based-Budgeting](https://github.com/abukangi447-eng/Bean-Based-Budgeting)

---

*Brewing better cloud economics, one block at a time.* ☕
