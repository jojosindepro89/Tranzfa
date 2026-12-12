# Backend architecture plan

## Current service boundary

The Spring service handles Tranzfa's customer authentication, 3FA/biometric passkeys, notifications, CBN tiered limits, VTU bill proxying, signed CBS webhooks, and Oreban CBS account/transfer integration. Live money settlement relies on connecting `OrebanBankingProvider` (`CBS_PROVIDER=oreban`), configuring a PostgreSQL 17 instance with backups in Nigeria, and registering the signed CBS webhook endpoint.

## Target request path

```mermaid
flowchart LR
    Mobile[Flutter client] --> Gateway[WAF and API gateway]
    Gateway --> Auth[Identity and session service]
    Auth --> App[Banking API]
    App --> Ledger[Ledger service]
    Ledger --> DB[(PostgreSQL primary)]
    App --> Queue[Transactional outbox]
    Queue --> Worker[Payment worker]
    Worker --> Partner[Licensed banking partner]
    Partner --> Webhook[Signed webhook endpoint]
    Webhook --> Ledger
    Worker --> Notify[Notification worker]
    Notify --> FCM[Firebase]
```

Keep the mobile app out of all settlement decisions. It may request an action and display a server response. The server owns identity, authorization, limits, quotes, available balance, payment status, and receipts.

## Money movement design before transfers

Build a general ledger before connecting transfer buttons to a live provider:

1. Store money in integer minor units and reject invalid currency precision.
2. Keep an immutable journal. Every posted transaction has balanced debit and credit entries in the same currency. Correct mistakes with a reversal entry; never edit a posted entry.
3. Give every client request an idempotency key scoped to the customer and operation. Store a request hash and return the original result for a retry with the same key. Reject reuse with a different request.
4. In one database transaction, authorize the user, validate KYC and limits, lock the source account, reserve funds, write a pending transfer, and write an outbox event.
5. After commit, a worker sends the payment to the partner with the provider's idempotency reference. Network calls must not run inside the database transaction.
6. Accept signed, timestamped webhooks with replay protection. Verify the final state with partner status queries when callbacks are delayed or lost.
7. Make state changes explicit: received, reserved, submitted, settled, failed, and reversed. Release a reservation only after a confirmed failure.
8. Reconcile the local journal to partner statements and settlement reports on a schedule. Alert on every unmatched item and retain an operator trail for review.

The current account onboarding makes an external provider call inside the customer registration transaction. Replace that with a provisioning workflow and idempotent retry process before scaling onboarding. The partner API may create an account even when the local database later rolls back.

## Security and reliability controls

- Keep API replicas stateless and use short lived access tokens. Store only hashes of refresh tokens and support revocation on every authenticated path.
- Apply distributed rate limits at the gateway. Add per identity, device, and IP limits for login, OTP resend, passkey challenges, KYC submission, AI, and payment initiation.
- Require step up authentication for new devices, sensitive profile changes, payee changes, and payment approval. Bind approvals to the exact amount, currency, payee, and request reference.
- Use role separation for customer support, operations, compliance, and engineering. Require maker and checker approval for manual adjustments and account restrictions.
- Keep credentials, identity numbers, account numbers, device tokens, and provider response bodies out of logs. Record actor, action, resource, request ID, outcome, and timestamp in a protected audit store.
- Use encryption in transit and at rest, managed key rotation, secret rotation, dependency scanning, image scanning, and least privilege for runtime and migration roles.
- Keep production, staging, and local data separate. Use only synthetic identities in local and test environments.
- Add an outbox and retry worker for notifications. Push delivery must not determine whether a payment succeeded.

## Operational targets to set

Before launch, define availability, response time, transaction processing, recovery point, and recovery time targets with the sponsor bank and operations team. Monitor database pool saturation, failed logins, provider latency, webhook lag, outbox backlog, ledger imbalance, reconciliation breaks, and failed deployments. Test restores and failover in a separate environment.

No hosting vendor, sponsor bank connection, production credential, or regulatory approval has been configured in this repository. Those are separate onboarding and governance steps.
