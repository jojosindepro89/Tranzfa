# Tranzfa Backend Service

This Java 21 and Spring Boot 4 service handles Tranzfa Digital Bank's customer authentication, 3FA/biometrics, SMS/Push notifications, CBN limit controls, transfers, cards, VTU billing, audit logging, and **Oreban Core Banking System (CBS)** integration. See `OREBAN_CBN_GUIDE.md` for full CBN compliance and Oreban onboarding steps.

---

## Current implementation

- **Authentication, password recovery & sessions**: JWT access tokens, rotating refresh tokens, single active mobile session, and `/api/v1/auth/password/{forgot,reset}` backed by `OtpServiceImpl` and `TermiiSmsDeliveryProvider` (fails closed when unconfigured).
- **Oreban CBS Integration**: `OrebanBankingProvider` (`CBS_PROVIDER=oreban`) handles KYC/customer onboarding, NUBAN provisioning, name enquiry, interbank transfers, and card issuing, with `CbsWebhookController` (`POST /api/v1/webhooks/cbs/oreban`) reconciling async settlements and inflows. `MockBankingProvider` is strictly limited to `SPRING_PROFILES_ACTIVE=local` testing.
- **KYC & CBN Limits**: `CbnLimitPolicyService` enforces CBN Tier 1/2/3 single-transaction, daily outflow, cumulative balance (₦300k / ₦500k / unlimited), and 24-hour ₦20,000 device-switch cooling-off rules.
- **Notifications, VTU & AI support**: Firebase Cloud Messaging + Termii DND SMS, server-side Pairgate VTU proxy (`/api/v1/vtu/*`), and optional OpenAI assistant.
- **Database**: PostgreSQL 17 schema managed by Liquibase (`001`–`024`) with transactional `ledger_entries`, `transactions`, `payment_cards`, `bill_payments`, `webhook_event_logs`, and `audit_logs`.

---

## Security foundations

The service uses password hashing, account lock counters, bearer tokens, and server owned account provisioning. The presence of these controls does not establish regulatory compliance. Product limits and verification rules must be approved for the actual license, sponsor bank, and operating model.

### Configured starter limits
- **Tier 1**: Phone verification. Daily transfer limit: NGN 50,000. Maximum cumulative balance: NGN 300,000.
- **Tier 2**: Verified Bank Verification Number (BVN) / National Identity Number (NIN). Daily transfer limit: NGN 200,000. Maximum cumulative balance: NGN 500,000.
- **Tier 3**: Verified Government ID document (National ID, International Passport, Voter's Card, or Driver's License) + Proof of Address. Daily transfer limit: NGN 10,000,000. Unlimited balance.

### Login lockouts
- **Password Credential**: 5 consecutive failed attempts trigger a 15-minute account lockout.
- **Transaction PIN (Factor 3)**: 3 consecutive failed attempts trigger an independent 15-minute PIN lockout, preventing unauthorized funds movement.

---

## Provider selection

The `local` Spring profile is the only profile that loads `MockBankingProvider` (local offline test simulator). Production and staging profiles select `OrebanBankingProvider` (`CBS_PROVIDER=oreban`) and real WebAuthn/Termii adapters, failing closed if secrets are missing.

| Subsystem | Local profile (`local` only) | Staging / Production profiles |
| :--- | :--- | :--- |
| OTP | Static test code (`123456`). | Generated 6-digit OTP via `TermiiSmsDeliveryProvider` (DND route). |
| Account provisioning & Transfers | `MockBankingProvider` local simulator. | Calls `OrebanBankingProvider` (`CBS_PROVIDER=oreban`). |
| Passkeys | Simulated local flow. | Yubico WebAuthn hardware verification. |

---

## Technology Stack

- **Runtime**: Java 21 (OpenJDK / Eclipse Temurin)
- **Framework**: Spring Boot 3.3+
- **Database**: PostgreSQL 16
- **Schema Management**: Liquibase
- **Security**: Spring Security 6, JJWT (HMAC-SHA256), BCrypt
- **WebAuthn**: Yubico java-webauthn-server
- **Documentation**: SpringDoc OpenAPI 2.5 / Swagger UI
- **Build System**: Maven Wrapper (`./mvnw`)

---

## Prerequisites and Environment Setup

### Prerequisites
- JDK 21 installed and configured on PATH
- Docker and Docker Compose (for PostgreSQL)
- Maven 3.9+ (or use included `./mvnw`)

### 1. Database setup
Start PostgreSQL locally from the backend directory:

```bash
docker compose up -d db
```

### 2. Configuration Profiles
Configuration settings reside in:
- `src/main/resources/application.properties` (base settings requiring explicit database, JWT, and partner URL values)
- `src/main/resources/application-local.properties` (local development profile with mock modes enabled)

Select the local profile explicitly and provide a local JWT signing secret:
```bash
export SPRING_PROFILES_ACTIVE=local
export JWT_SECRET="$(openssl rand -base64 48)"
```

The base profile does not activate local settings or provide fallback signing/provider secrets. The `local` profile has a local only signing key for convenience. Mock providers are loaded only in `local`; other profiles connect to Oreban CBS (`CBS_PROVIDER=oreban`) and Termii SMS (`SMS_PROVIDER=termii`).

### 3. Build and Test
Run the full test suite (56 tests covering domain logic, auth strategies, and providers):

```bash
./mvnw clean test
```

### 4. Run the Application
Start the Spring Boot service:

```bash
./mvnw spring-boot:run
```

The service will start on port `8080`.

- Swagger UI: `http://localhost:8080/swagger-ui.html`
- OpenAPI Specification: `http://localhost:8080/v3/api-docs`
- Health Endpoint: `http://localhost:8080/actuator/health`

### AI Assistant

The authenticated assistant endpoint is `POST /api/v1/ai/chat`. It sends the
current prompt and up to 12 recent chat messages to the OpenAI Responses API.
Set `AI_ENABLED=true` and `OPENAI_API_KEY` in the backend deployment secret
store; `OPENAI_MODEL` is optional. Never place the API key in Flutter build
settings or source control.

Customers choose whether account context may be used through
`PUT /api/v1/ai/data-consent` with `{"approved": true|false}`. The backend saves
that choice and only when enabled includes the current available balance,
effective daily transfer limit, and KYC tier. Chat context is sent to OpenAI
after the user chooses to use the AI. The app sends `store: false` and does not
persist conversation messages. Transaction history is not connected. The AI
is for financial education and app support; it is not a licensed adviser and
cannot execute banking actions. Account context leaves this service for the AI
provider. Keep the feature disabled for regulated customer data until data
location and vendor controls have been reviewed by the institution.

---

## API Reference and Authentication Flows

### 1. Customer Onboarding Flow
1. **Initiate Phone Onboarding**: `POST /api/v1/auth/initiate-phone`
   - Request: `{"phone": "+2348012345678"}`
   - Action: Validates uniqueness and requests an OTP. The local profile uses a fixed test code. Other profiles fail closed until an OTP provider is connected.
2. **Verify Phone OTP**: `POST /api/v1/auth/otp/verify`
   - Request: `{"identifier": "+2348012345678", "otpCode": "123456", "purpose": "REGISTRATION"}`
   - Action: Validates code and issues a signed JWT `verificationToken`.
3. **Register Personal Details**: `POST /api/v1/auth/personal-details`
   - Request includes `phone`, `verificationToken`, names, BVN/NIN, date of birth, address, and device metadata.
   - Action: Creates customer identity, provisions a 10-digit NUBAN savings account, binds the device, and issues `accessToken` and `refreshToken`.
4. **Submit KYC Document Details**: `POST /api/v1/auth/upload-document` (Bearer Auth)
   - Request includes document type, ID number, and image URLs.
   - Action: Stores document references for review. This endpoint does not upload files or implement a complete KYC provider workflow.

### 2. Dedicated Login Endpoints

Tranzfa supports 4 distinct login methods through `POST /api/v1/auth/login`:

#### Method A: Password Login
```json
{
  "identifier": "+2348012345678",
  "loginMethod": "PASSWORD",
  "password": "Password123!",
  "userType": "CUSTOMER",
  "deviceId": "dev-ios-a918f-2831",
  "deviceName": "iPhone 15 Pro"
}
```

#### Method B: 4-Digit PIN Login (Factor 3)
```json
{
  "identifier": "+2348012345678",
  "loginMethod": "PIN",
  "pin": "1234",
  "userType": "CUSTOMER",
  "deviceId": "dev-ios-a918f-2831",
  "deviceName": "iPhone 15 Pro"
}
```

#### Method C: Biometric Passkey Login (FIDO2)
- Step 1: `POST /api/v1/auth/passkey/login-challenge?identifier=+2348012345678` returns a cryptographic nonce.
- Step 2: Device authenticates via FaceID/TouchID and submits the signed assertion:
```json
{
  "identifier": "+2348012345678",
  "loginMethod": "PASSKEY",
  "credentialId": "cred_ios_f81729",
  "challenge": "challenge_nonce_from_step_1",
  "signature": "authenticator_signature",
  "signCount": 1,
  "userType": "CUSTOMER",
  "deviceId": "dev-ios-a918f-2831",
  "deviceName": "iPhone 15 Pro"
}
```

#### Method D: OTP Login
- Step 1: `POST /api/v1/auth/login` with `loginMethod: "OTP"`. Returns `requiresOtp: true` and a `challengeToken`.
- Step 2: `POST /api/v1/auth/otp/verify` with `purpose: "LOGIN_2FA"` and `otpCode: "123456"`. Issues `accessToken` and `refreshToken`.

### 3. Transaction PIN Management
- `POST /api/v1/auth/pin/set`: Sets the 4-digit PIN (requires `BearerAuth`).
- `POST /api/v1/auth/pin/verify`: Verifies the 4-digit PIN (requires `BearerAuth`).

### 4. FIDO2 Biometric Hardware Key Management
- `POST /api/v1/auth/passkey/register-challenge`: Generates challenge for WebAuthn credential creation.
- `POST /api/v1/auth/passkey/register`: Stores public key and credential ID from hardware keystore.
- `GET /api/v1/auth/passkey/devices`: Lists registered biometric authenticators.
- `DELETE /api/v1/auth/passkey/{credentialId}`: Revokes an authenticator.

### 5. Session & Token Management
- `GET /api/v1/auth/me`: Retrieves authenticated customer profile and primary account details.
- `POST /api/v1/auth/refresh-token`: Rotates access and refresh tokens.
- `POST /api/v1/auth/logout`: Revokes active refresh token session.

### 6. Back-Office Compliance Operations
- `POST /api/v1/compliance/kyc/{verificationId}/review`: Available only to identities with `ROLE_COMPLIANCE_OFFICER` or `ROLE_SUPER_ADMIN`. It approves or rejects submitted KYC records and updates the configured tier.

---

## Postman Collection

A complete Postman collection is included in the repository at:

```
backend/postman/Tranzfa_Core_Banking_Auth.postman_collection.json
```

### Import Instructions
1. Open Postman.
2. Click **Import** in the upper left corner.
3. Select `backend/postman/Tranzfa_Core_Banking_Auth.postman_collection.json`.
4. The collection includes pre-configured collection variables (`baseUrl`, `testPhone`, `testPassword`, `testPin`, `deviceId`, etc.).
5. Test scripts automatically extract and chain tokens across requests (`verificationToken`, `accessToken`, `refreshToken`, `passkeyChallenge`), enabling seamless end-to-end execution without manual copy-pasting.

---

## Exception Handling and HTTP Status Codes

The application uses a centralized exception resolver (`GlobalExceptionHandler`) to ensure all errors return structured JSON envelopes with standard HTTP status codes:

- **400 Bad Request**: Input validation failures, missing parameters, malformed JSON bodies.
- **401 Unauthorized**: Invalid credentials, incorrect PIN, expired or mismatched OTP, revoked tokens.
- **403 Forbidden**: Access denied, insufficient roles or permissions.
- **404 Not Found**: Customer, identity, or account records not found.
- **405 Method Not Allowed**: Unsupported HTTP methods.
- **409 Conflict**: Duplicate phone, email, or database constraint violations.
- **502 Bad Gateway**: Third-party provider API failures (Oreban CBS, Pairgate, SMS aggregators).
- **500 Internal Server Error**: Unexpected application errors.

Standard error response envelope:
```json
{
  "status": "error",
  "message": "Detailed description of error condition",
  "data": null,
  "errors": {
    "fieldName": "Validation constraint message"
  },
  "timestamp": "2026-10-08T12:00:00Z"
}
```

---

## License

Proprietary and confidential. Copyright (c) 2026 RD Group / Tranzfa. All rights reserved.
