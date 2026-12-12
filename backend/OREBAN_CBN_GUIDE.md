# Tranzfa Backend Architecture: CBN Standards, Database Stack & Oreban CBS Integration

This document defines Tranzfa Digital Bank's Spring Boot 4 backend architecture (`backend/`), Central Bank of Nigeria (CBN) digital banking compliance controls enforced in code, database/infrastructure stack, and integration guide for **Oreban Core Banking System (CBS)** (e.g., Vhagar core banking APIs).

---

## 1. Recommended Database & Server Infrastructure

| Layer | Technology | Purpose | CBN Data Localisation Requirement |
| :--- | :--- | :--- | :--- |
| **Primary Relational DB** | **PostgreSQL 17** (with synchronous HA standby + WAL PITR) | ACID ledger journal (`ledger_entries`), `transactions`, `accounts`, `identities`, `customers`, `kyc_verifications`, `audit_logs`, `webhook_event_logs` | Must run inside Nigeria (e.g., Lagos Tier III/IV DC: Rack Centre / MDXi / AWS Lagos Local Zone) with encrypted backups kept in-country per CBN January 1, 2027 mandate. |
| **In-Memory Cache / State** | **Redis 7** (TLS + ACLs, Nigerian VPC) | Distributed WebAuthn challenge store (`WebAuthnSessionStore`), OTP velocity throttling, API rate limiting across horizontal pods | Hosted in the same Nigerian private subnet as PostgreSQL and Spring Boot API instances. |
| **Document Object Store** | **Private S3-compatible Bucket** (Nigeria region, KMS CMK) | Encrypted KYC ID images, utility bills, selfie liveness artifacts (`kyc_verifications.document_url`) | Server-side KMS encryption, private ACL (no public URLs), 5-year AML/CFT retention. |
| **Backend Compute** | **Spring Boot 4.0.3 / Java 21** (non-root Docker container behind WAF + TLS 1.3 LB) | Stateless REST middleware (`Authorization: Bearer JWT`, HMAC webhooks, Termii SMS, Pairgate VTU, OpenAI proxy) | Restricted outbound NAT egress allowlist to Oreban CBS, Termii SMS, FCM, and Pairgate. |
| **Migrations & Auditing** | **Liquibase** (`db.changelog-master.xml`) + `hibernate.ddl-auto=validate` | Versioned schema evolution (`001`–`024`) with least-privilege runtime DB user vs migration role | Separate `LIQUIBASE_USERNAME` and runtime `SPRING_DATASOURCE_USERNAME` in secrets manager. |

---

## 2. Responsibility Boundary: Tranzfa Backend vs Oreban CBS

Tranzfa's Spring Boot middleware sits cleanly between the Flutter mobile app and Oreban CBS:

| Domain | Owned by Tranzfa Spring Boot + PostgreSQL | Owned by Oreban CBS |
| :--- | :--- | :--- |
| **Auth & Sessions** | `Identity`, BCrypt password, Forgot/Reset Password (`PASSWORD_RESET`), JWT access + rotating SHA-256 refresh tokens, single active mobile session | Not required in CBS |
| **3FA & Biometrics** | 4-digit BCrypt `PinCredential` (3-attempt 15m lockout), FIDO2/WebAuthn hardware passkeys (`YubicoWebAuthnProvider`), SMS OTP (`OtpServiceImpl` + `TermiiSmsDeliveryProvider`) | Optional CBS step-up confirmation |
| **Onboarding & KYC** | Captures profile & consent, stores masked references in `kyc_verifications`, calls `CoreBankingProvider.createAccount` / `syncCustomerKyc` | Official NIBSS BVN, NIMC NIN, Watchlist/PEP screening, CIF onboarding & **10-digit NUBAN** allocation |
| **Transfers & Ledger** | Idempotency keys (`transactions`), CBN single/daily/cooldown checks (`CbnLimitPolicyService`), local balance projection (`accounts`, `ledger_entries`) | Authoritative GL settlement, NIBSS NIP Name Enquiry & Interbank Clearing |
| **Webhooks & Notifications** | Signed callback ingestion (`CbsWebhookController`), `webhook_event_logs` deduplication, In-app Inbox (`CustomerNotification`) & FCM Push (`CustomerNotificationPushListener`) | Fires `transfer.completed`, `transfer.failed`, `account.credited`, `kyc.approved` webhooks |

> **What is `MockBankingProvider`?**
> `MockBankingProvider` is strictly a local offline test simulator that activates **only** when you run Spring Boot with `SPRING_PROFILES_ACTIVE=local` and `CBS_PROVIDER=mock`. It generates dummy 10-digit account numbers and simulates transfers in-memory so you can test the mobile app on your laptop without connecting to live Oreban servers. In staging or production (`!local`), `BankingProviderConfiguration` blocks `MockBankingProvider` completely so only `OrebanBankingProvider` can run.

---

## 3. CBN Digital Banking Policies Enforced in Code

1. **Three-Tier Risk-Based KYC Limits** (`KycTier.java` + `CbnComplianceProperties.java` + `CbnLimitPolicyService.java`):
   - **Tier 1** (Phone + starter BVN/NIN): Single & daily outflow cap **₦50,000** (`5,000,000` kobo); cumulative balance cap **₦300,000** (`30,000,000` kobo).
   - **Tier 2** (BVN + NIN + Photo ID + Address): Single & daily outflow cap **₦200,000** (`20,000,000` kobo); cumulative balance cap **₦500,000** (`50,000,000` kobo).
   - **Tier 3** (Full CDD + Verified Physical Address / Liveness): Single transfer cap **₦5,000,000** (`500,000,000` kobo), configurable daily cap **₦10,000,000**, **unlimited cumulative balance**.
   - Incoming deposits via `CbsWebhookService` check `exceedsMaxCumulativeBalance(...)` and place excess credits on `PENDING_REVIEW` hold until KYC tier upgrade.
2. **CBN Single-Device Binding & 24-Hour Cooling-Off Period** (`AuthHelper.java`, `CbnLimitPolicyService.java`):
   - Logging in on a new device revokes prior active sessions, triggers `LOGIN_2FA` OTP verification, records `Customer.lastDeviceSwitchAt`, and caps effective daily outflows at **₦20,000 for 24 hours**.
3. **Immutable Audit Trail & PII Hygiene** (`AuditService.java`, `audit_logs` table `014`):
   - Logs security and financial actions (`PASSWORD_RESET`, `CARD_ISSUED`, `TRANSFER_*`, `BILL_PAYMENT_*`, `WEBHOOK_*`) without logging raw PINs, OTP codes, CVVs, or unmasked BVN/NIN numbers.
4. **CBN Payment Data Localisation**:
   - All `transactions`, `ledger_entries`, `customers`, `kyc_verifications`, `webhook_event_logs`, and `audit_logs` remain in Nigeria-hosted PostgreSQL nodes and backups (mandatory full compliance: **January 1, 2027**).

---

## 4. Connecting Oreban CBS

Set these environment variables when linking Oreban sandbox or production (no Java code changes needed):

```bash
CBS_PROVIDER=oreban
OREBAN_BASE_URL=https://api.sandbox.oreban.ng
OREBAN_API_KEY=<oreban_api_key>
OREBAN_CLIENT_ID=<tranzfa_client_id>
OREBAN_CLIENT_SECRET=<tranzfa_client_secret>
OREBAN_WEBHOOK_SECRET=<hmac_sha256_webhook_secret>
OREBAN_BANK_CODE=<assigned_nibss_institution_code>
OREBAN_BANK_NAME="Tranzfa Digital Bank"

# Path overrides to match Oreban API endpoints verbatim:
OREBAN_CREATE_ACCOUNT_PATH=/api/v1/customers/accounts
OREBAN_NAME_ENQUIRY_PATH=/api/v1/transfers/name-enquiry
OREBAN_TRANSFER_PATH=/api/v1/transfers
OREBAN_TRANSFER_STATUS_PATH=/api/v1/transfers/{reference}
OREBAN_KYC_SYNC_PATH=/api/v1/kyc/verify
OREBAN_CARD_ISSUE_PATH=/api/v1/cards

# Nigerian SMS OTP Gateway (Termii DND route):
OTP_MOCK_MODE=false
SMS_PROVIDER=termii
TERMII_API_KEY=<termii_api_key>
TERMII_SENDER_ID=Tranzfa
TERMII_CHANNEL=dnd
```

### Webhook Callback Registration at Oreban
Configure Oreban's webhook callback URL to:
`https://<your-api-domain>/api/v1/webhooks/cbs/oreban`
Sign webhook payloads with HMAC-SHA256 hex digest in header `X-Oreban-Signature` (using `OREBAN_WEBHOOK_SECRET`).
Supported events handled automatically by `CbsWebhookService`:
- `transfer.completed` / `transfer.success`
- `transfer.failed` / `transfer.reversed`
- `account.credited` / `deposit.received` / `inflow`
- `kyc.approved` / `kyc.upgraded` / `kyc.rejected`
