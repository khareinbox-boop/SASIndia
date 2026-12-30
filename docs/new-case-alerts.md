# New case alerts: setup

The app is ready to receive alerts. Two things are needed to turn them on.

## 1. Firebase (SAS India, about 10 minutes, free)
1. At https://console.firebase.google.com create a project, e.g. "SAS India".
2. Add an Android app with package name `org.sasindia.app`.
3. Download `google-services.json` and put it in the `app/` folder of this repository.
4. Project settings > Service accounts > Generate new private key. Give this file
   **only** to the website developer, privately. Never commit it here or share it in chat.

To test before the website is ready: sign in to the app as admin, then in Firebase open
Messaging, create a notification campaign and target the topic `new-cases`.

## 2. Website (web developer)
Run this on the **server**, once per case, at the point where the case is saved as
registered (after the filing payment is verified). Razorpay can repeat a webhook, so send
only when the case first changes to registered.

```js
// npm install firebase-admin
import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getMessaging } from "firebase-admin/messaging";

export async function alertAdminsNewCase() {
  if (!getApps().length) {
    // Contents of the private key file, kept in a server environment variable
    initializeApp({ credential: cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)) });
  }
  await getMessaging().send({
    topic: "new-cases",
    data: { type: "new_case" },
    android: { priority: "high", ttl: 24 * 60 * 60 * 1000 },
  });
}
```

Call it with `await` inside try/catch, so a failed alert never blocks a registration.

**Do not add names, phone numbers, case numbers or any case details to the message.**
A topic is not a private channel. The app shows its own fixed text, and the admin sees the
details after opening the panel.

## 3. Staying signed in
The app keeps the website's login cookie until the admin logs out, but the website decides
when that login expires. For "signed in until logout", give the admin session cookie a long
life (e.g. 90 days, renewed on use) and keep it `HttpOnly`, `Secure` and `SameSite=Lax`.
Provide a way to end all sessions for an account, in case a phone is lost.
