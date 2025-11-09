# Actura

## Overview

**Actura** is a simplified **Decentralized Autonomous Organization (DAO)** framework built in **Clarity**. It enables communities to form DAOs with member participation, proposal creation, voting, and treasury management. The contract provides a modular foundation for on-chain governance using STX or SIP-010 compliant tokens for membership and voting power.

## Key Features

* **DAO Creation:** Users can launch new DAOs with a defined governance token, membership threshold, and default voting rules.
* **Membership System:** Supports two membership modes—simple joining or token-based joining with voting power tied to token holdings.
* **Proposal Management:** Members can submit governance proposals with detailed descriptions and titles.
* **Voting Mechanism:** Each proposal undergoes a timed voting period where members cast votes proportionally to their voting power.
* **Automated Settlement:** Proposals are finalized based on quorum and majority thresholds, updating status as "passed" or "rejected."
* **Treasury Management:** Each DAO includes a STX treasury that supports deposits and withdrawals controlled by DAO admins.
* **Governance Settings:** Admins can adjust quorum, voting period, and proposal requirements dynamically.

## Contract Components

### Data Structures

* **dao-registry:** Records DAO metadata (creator, name, description, governance token, threshold, status).
* **settings-registry:** Stores voting parameters like quorum, period, and majority threshold.
* **member-registry:** Tracks DAO members, their admin status, and voting power.
* **proposal-registry:** Keeps proposals, voting data, and outcome statuses.
* **vote-registry:** Stores individual member votes with timestamps.
* **treasury-registry:** Maintains DAO STX balances.
* **dao-counter / proposal-counter:** Keeps count of created DAOs and proposals.

### Error Constants

Defines standard error responses for missing records, inactive DAOs, invalid parameters, duplicate votes, and balance issues.

### Core Functions

* **(new-dao)** – Creates a new DAO and initializes its default governance settings.
* **(join-simple)** – Allows any user to join a DAO with default voting power.
* **(join-with-token)** – Grants membership based on token holdings meeting the membership threshold.
* **(update-settings)** – Enables DAO admins to adjust governance parameters.
* **(new-proposal)** – Allows members with sufficient voting power to create new proposals.
* **(cast-vote)** – Lets members vote for or against a proposal, weighted by voting power.
* **(settle-proposal)** – Finalizes proposals after the voting period, marking them as “passed” or “rejected.”
* **(deposit-funds)** – Adds STX to the DAO’s treasury.
* **(withdraw-funds)** – Allows DAO admins to send STX from the treasury to designated recipients.

### Read-Only Functions

Provides transparent access to DAO state:

* **(fetch-dao)** – Retrieve DAO details.
* **(fetch-proposal)** – View proposal information.
* **(fetch-member)** – Check membership data.
* **(fetch-settings)** – Get current governance settings.
* **(fetch-treasury)** – View DAO treasury balance.
* **(fetch-vote)** – Review individual vote records.
* **(fetch-dao-counter)** – Get total DAOs created.

## Summary

**Actura** delivers a robust yet flexible DAO foundation for decentralized governance on the Stacks blockchain. With features for member management, proposals, voting, and treasury oversight, it allows communities to coordinate transparently, automate decision-making, and manage shared assets without centralized control.
