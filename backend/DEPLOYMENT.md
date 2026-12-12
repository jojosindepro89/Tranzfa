# Backend deployment

## What exists today

Deploy the Spring Boot service from `backend/Dockerfile`. The image runs Java 21 as a non root user and includes a health check. The `local` profile and `docker-compose.yml` are for development only.

The backend manages customer authentication, SMS OTP delivery, FIDO2 passkeys, 4-digit PINs, push/in-app notifications, CBN KYC limit enforcement, transfers, virtual/physical card issuing, Pairgate VTU billing, audit logging, and Core Banking System (CBS) integration via **Oreban**. Keep environments on sandbox/test credentials until Oreban CBS production keys and PostgreSQL backups are verified.

The repository root `vercel.json` is for the Flutter web client. It does not deploy the Spring backend.

## Recommended hosting layout

```mermaid
flowchart LR
    App[Flutter app] --> Edge[TLS gateway and WAF]
    Edge --> Service[Private Spring service]
    Service --> DB[(Private PostgreSQL)]
    Service --> Bank[Banking partner API]
    Service --> SMS[SMS provider to configure]
    Service --> Outbox[(Notification outbox to build)]
    Outbox --> Worker[Private worker to build]
    Worker --> FCM[Firebase Cloud Messaging]
```

Run the service in a private network behind a TLS gateway. Keep PostgreSQL private and allow connections only from the application and a migration job. Use a managed PostgreSQL cluster with encryption, point in time recovery, deletion protection, monitoring, and tested restore procedures. Keep staging and production databases separate.

Set gateway limits for request size, connection count, and bursts. Apply stricter limits to login, OTP, passkey, KYC, and AI routes. The application does not yet have a distributed rate limiter, so do not expose it directly to the public internet without gateway protection.

For scale, use stateless API replicas, a measured connection pool, and a queue worker for notifications. Size the database pool across all replicas so the combined maximum stays below the database connection budget. The current push listener is not a durable queue. Build an outbox and retry worker before relying on push delivery for operational alerts.

## Required configuration

Put secrets in the host secret manager. Do not commit them, place them in Flutter build values, or pass them as Docker build arguments.

| Variable | Purpose |
| --- | --- |
| `SPRING_DATASOURCE_URL` | Private PostgreSQL URL. Use TLS with certificate validation. |
| `SPRING_DATASOURCE_USERNAME` | Runtime database user. |
| `SPRING_DATASOURCE_PASSWORD` | Runtime database password. |
| `JWT_SECRET` | Random secret of at least 32 bytes. Rotating it signs out existing sessions. |
| `CBS_PROVIDER` | Core banking adapter (`oreban` in production, `mock` only in `local` development). |
| `OREBAN_BASE_URL`, `OREBAN_API_KEY`, `OREBAN_WEBHOOK_SECRET` | Oreban CBS endpoint URL, API key, and HMAC-SHA256 webhook signing secret. |
| `SMS_PROVIDER` and `TERMII_API_KEY` | Transactional OTP SMS provider (`termii` DND channel in production). |
| `CORS_ALLOWED_ORIGINS` | Exact comma separated browser origins. Leave empty for native mobile only. Never use `*`. |
| `DB_POOL_MAX_SIZE` and `DB_POOL_MIN_IDLE` | Tune against replica count and database limits. |
| `API_DOCS_ENABLED` | Keep false outside private development. |
| `AI_ENABLED` and `OPENAI_API_KEY` | Optional server side AI settings. Store the key only in the host secret manager. |
| `PUSH_ENABLED` and `FIREBASE_PROJECT_ID` | Optional push delivery settings. |

Use a separate database principal for Liquibase migrations and the runtime service. Run migrations once in a release job, then set `LIQUIBASE_ENABLED=false` on API replicas. Give the runtime role only the data permissions it needs.

## Nigerian data handling

If the operating institution is subject to CBN requirements, confirm the applicable localization and outsourcing controls with its compliance team before choosing a host or AI provider. The CBN FAQ says regulated payment transaction data and supporting operational datasets must remain under Nigerian governance through processing, storage, backups, logs, and disaster recovery. It says the localization mandate takes full effect on 1 January 2027. [CBN Data Localisation FAQ](https://www.cbn.gov.ng/Out/2026/CCD/FAQ%20Data%20Localisation%20Updated%2004-11-2026.pdf)

The AI endpoint is disabled by default. It can send chat content and, with the customer's consent, account balance, transfer limit, and KYC tier to OpenAI. Consent alone does not settle data residency or outsourcing requirements. Keep AI disabled for regulated customer data until the approved processing location, data scope, retention, and vendor controls are confirmed. A local model or a reviewed in country AI service may be required.

## Release steps

1. Build and scan an immutable image in CI.
2. Provision the private database and backup policy in the approved region.
3. Run Liquibase as a one time release job with the migration principal.
4. Deploy API replicas with runtime only database access and required secrets.
5. Verify health, provider connectivity, OTP delivery, alerting, backup restore, and deployment rollback in staging.
6. Keep customer money movement disabled until the ledger and payment controls in `ARCHITECTURE.md` are implemented and independently reviewed.

Build the container from the repository root:

```sh
docker build -t tranzfa-core-service -f backend/Dockerfile backend
```
