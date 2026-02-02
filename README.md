A blockchain-based solution for managing community savings groups, providing transparent tracking of member contributions, meeting records, loan distributions, and group payouts.

## Overview

This smart contract digitizes traditional village savings and loan associations (VSLAs), commonly known as "merry-go-rounds" or "ROSCAs" in various communities. It maintains immutable records of all financial activities, ensures fair distribution of funds, and automates meeting management.

## Core Features

### Member Management
- Register new members with initial contribution requirements
- Track active/inactive member status
- Maintain member contribution history
- Calculate individual member balances

### Meeting Records
- Schedule and record regular group meetings
- Track attendance for each session
- Document meeting resolutions and decisions
- Maintain chronological meeting history

### Contribution Tracking
- Record individual member contributions per cycle
- Enforce minimum contribution amounts
- Calculate total pool balance
- Track contribution dates and amounts

### Loan Management
- Process loan requests from members
- Set interest rates and repayment terms
- Track outstanding loans
- Record loan repayments with interest
- Validate borrower eligibility

### Payout Distribution
- Calculate individual member payouts based on contributions
- Execute fair distribution cycles
- Track payout history
- Manage cycle completion and new cycle initialization

## Technical Specifications

### Data Structures
- Member profiles with balances and participation records
- Meeting logs with attendance and decisions
- Contribution records with timestamps
- Loan ledger with repayment schedules
- Payout distribution records

### Administrative Functions
- Group initialization and configuration
- Member approval and removal
- Meeting scheduling
- Cycle management
- Emergency pause/resume functionality

## Usage

### For Group Administrators
1. Initialize the savings group with founding parameters
2. Add and approve new members
3. Schedule regular meetings
4. Process contribution records
5. Review and approve loan applications
6. Execute payout distributions

### For Members
1. Register with initial contribution
2. Make regular contributions
3. Request loans when eligible
4. Repay loans with interest
5. Receive fair payouts during distribution cycles

## Security Features

- Owner-only administrative functions
- Member eligibility validation
- Contribution amount verification
- Loan repayment enforcement
- Balance integrity checks

## Smart Contract Functions

The contract provides comprehensive functions for all aspects of savings group management, ensuring transparency, fairness, and automated enforcement of group rules.
