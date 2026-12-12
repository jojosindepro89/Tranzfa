# tranzfa_bank

A new Flutter project.

## AI and push notification setup

The AI assistant supports the Spring backend and OpenAI Responses API (`gpt-4.1-mini`). It can help
with Naira budgeting, recurring bill tracking, transfer limit questions, and app troubleshooting.
On the first message in a screen session, each customer chooses whether to send only their prompt
and recent chat context, or also share an anonymized account snapshot (balances, daily transfer
limit, KYC tier, and bill/activity summaries without full account or phone numbers). That
account data choice is saved by the backend and can be changed from the privacy pill in the header.
Transaction identifiers, OTPs, PINs, BVNs, and passwords are redacted before sending.

To enable server side model responses in production, deploy the backend with `AI_ENABLED=true`,
`OPENAI_API_KEY` in the deployment secret store, and optionally `OPENAI_MODEL` (defaults to
`gpt-4.1-mini`). Never ship an OpenAI API key in release Flutter builds. For local debug testing
on a device before deploying the Spring backend, add `OPENAI_API_KEY` and `OPENAI_MODEL` to the
gitignored `.dart-defines.local.json` file and launch with `--dart-define-from-file=.dart-defines.local.json`.
The assistant provides educational guidance, not regulated financial advice, and cannot initiate
transactions or change account settings.

The app now listens for Firebase Cloud Messaging notifications and displays
received messages in its Notifications screen. To enable delivery, register
the Android and iOS app IDs in a Firebase project and run the FlutterFire
configuration for this project. iOS also requires Push Notifications and
Background Modes capabilities plus an APNs key uploaded to Firebase. The app
requests permission only after the user opts in. After sign-in, its FCM token
is registered with the authenticated Spring endpoint at
`POST /api/v1/notifications/devices`; the Spring migration stores the token per
identity. The backend does not yet have an FCM sender wired to banking events,
so use Firebase Console test messages for device checks until a server-side
sender is configured. Use generic notification text and do not put balances,
account numbers, OTPs, or other financial details in push payloads.

## Nigerian onboarding and preferences

Sign-up defaults to Nigeria (+234), verifies the phone by SMS before creating
the account, collects real personal details, and saves an optional marketing
email preference (off by default). A separate optional push alert choice
requests OS permission only after account creation. Users can change push and
marketing preferences from Profile. Local OTP delivery is still simulated by
the Spring local profile (development code `123456`); connect a transactional
SMS provider before expecting a code to arrive on a Nigerian phone. Production
OTP mode intentionally fails closed until a delivery provider is implemented;
it does not write OTP values to server logs.

For an early development stack, Firebase Cloud Messaging is a no-cost Firebase
product. A free Supabase Postgres project can support a demo database, but its
free tier is limited and projects can pause after inactivity; do not put real
banking customer data or production ledgers on a hobby tier. Nigeria SMS is
pay-per-message with destination rates and sender-ID requirements; providers
such as Termii and Africa's Talking support transactional messaging, subject to
account and sender registration. Check current pricing and Nigerian requirements
before sending real OTPs.

Brevo's free plan advertises 300 email sends per day. It may work for early
opt-in product email after a verified sender and server-side API key are
configured. No marketing email provider is connected yet.

Setup references:

- [FlutterFire setup](https://firebase.google.com/docs/flutter/setup)
- [Firebase Cloud Messaging for Flutter](https://firebase.google.com/docs/cloud-messaging/flutter/get-started)
- [Firebase pricing plans](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)
- [Supabase pricing](https://supabase.com/pricing)
- [Termii pricing](https://termii.com/pricing)
- [Africa's Talking Nigeria SMS requirements](https://help.africastalking.com/en/articles/2241664-does-africa-s-talking-support-sending-of-sms-to-dnd-numbers-in-nigeria)
- [Brevo free plan limits](https://help.brevo.com/hc/en-us/articles/208580669-FAQs-What-are-the-limits-of-the-Free-plan)

## Authentication backend

Password and PIN authentication use the Spring backend under `backend/`. The
backend OTP endpoint has no live SMS provider yet and fails closed outside the
local profile. Set `API_BASE_URL` to the deployed Spring service when building the
app, for example with
`flutter run --dart-define=API_BASE_URL=https://your-api.example.com`.
Optionally set `AUTH_API_BASE_URL` separately if authentication is hosted at a
different URL. The old Express mock backend has been removed. The root Vercel
configuration serves Flutter web and does not deploy the Spring service. The
Spring service needs its database, approved account provider, and OTP provider
configured before customer onboarding can complete.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.


## Server-side push delivery configuration

The mobile app loads Firebase configuration from build-time Dart defines; these values identify the Firebase app and are not service-account credentials:

```bash
flutter run \
  --dart-define=API_BASE_URL=https://your-api.example.com \
  --dart-define=AUTH_API_BASE_URL=https://your-api.example.com \
  --dart-define=FIREBASE_API_KEY=your-firebase-web-api-key \
  --dart-define=FIREBASE_APP_ID=your-mobile-app-id \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=your-sender-id \
  --dart-define=FIREBASE_PROJECT_ID=your-firebase-project-id \
  --dart-define=FIREBASE_IOS_BUNDLE_ID=your.ios.bundle.id
```

For production builds, set the same public Firebase app values in the build pipeline. On the backend, enable push with `PUSH_ENABLED=true` and `FIREBASE_PROJECT_ID`; provide Google Application Default Credentials through the hosting platform's workload identity or `GOOGLE_APPLICATION_CREDENTIALS`. Never commit a service-account key. The server persists inbox notifications and sends generic push text after database commit; account balances, account numbers, OTPs, and PINs must stay out of push payloads. iOS also needs APNs configured in Firebase. Until these Firebase values and backend credentials are supplied, the inbox remains available when the backend is configured, while remote push delivery stays disabled.
