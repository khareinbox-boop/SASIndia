# SAS India Android app

Native home screen and tab bar around the live pages of sasindia.org, so website
updates show in the app without a new release.

## Get a test APK
**GitHub (nothing to install):** create a private repository, upload this folder's
contents including the hidden `.github` folder, open the Actions tab, wait for
"Build Android app" to finish and download `SASIndia-test-apk`. Unzip it and
install the APK on a phone. If a later test build won't install, uninstall the old one first.

**Android Studio:** open this folder, let it sync, press Run.

## New case alerts and admin login
See `docs/new-case-alerts.md`.

## Test before publishing
1. Report a case: fill the form, record the video, pay. Try GPay, PhonePe, a card and net banking.
2. Donate: a small payment, and check the receipt email.
3. Track a real case number.
4. Volunteer and intern forms, including any file upload.
5. Aeroplane mode: the "didn't load" screen and Try again.
6. Refuse camera permission once: the app should explain how to allow it.

If UPI apps don't open from Razorpay, ask your web developer to check Razorpay's
guidance on UPI inside an Android WebView. The app adds `SASIndiaApp/1.0` to its
user agent so the website can recognise it.

## Publish
1. Create a signing key and back it up somewhere safe:
   `keytool -genkeypair -v -keystore release.jks -alias sasindia -keyalg RSA -keysize 2048 -validity 10000`
2. In GitHub, Settings > Secrets and variables > Actions, add `KEYSTORE_BASE64`
   (output of `base64 -w0 release.jks`), `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.
   Never commit the key file.
3. Run the workflow again and upload `SASIndia-play-store-bundle` to Play Console.
4. Play listing: use `play-store-icon-512.png` and https://sasindia.org/policies/privacy.
   In the Data safety form, declare what the site collects (name, phone, email, address,
   PAN, video and audio, payment details).

The app ID `org.sasindia.app` cannot change after the first Play upload.
Raise `versionCode` in `app/build.gradle` for every upload.

## Where to change things
- Home screen links and tabs: arrays at the top of `MainActivity.java`
- Colours: `app/src/main/res/values/colors.xml`
- Payment, pop-up and external-link handling: `WebPane.java`
