# SAS India iPhone app

The iPhone version of the Android app in this repository: the same native home screen,
tabs and admin case alerts around the live pages of sasindia.org. Needs iOS 15 or later.

## What differs from Android
- **Donate opens Safari.** Apple does not let apps collect charity donations inside the app
  unless Apple has approved the nonprofit (guidelines 3.2.1(vi) and 3.2.2(iv)).
- There is no file like an APK that installs on any iPhone. Phones get the app through
  TestFlight or the App Store, and both need a paid Apple Developer membership.
- Pages have a Back button at the top, because iPhones have no system Back button.
- Files such as receipts download in the app and open the share sheet.

## Check that it builds (no Mac or Apple account needed)
Push the repository and open the Actions tab. "Build iOS app" builds the app, opens the main
screens on a simulated iPhone and saves screenshots in the `SASIndia-ios-test` downloads.
If it says no runner was available, GitHub was short of Macs: press Re-run jobs later.

On a Mac: open `SASIndia.xcodeproj` in Xcode 26.2 or later and press Run.

## Put it on iPhones with TestFlight
1. Join the Apple Developer Program. Enrol as an organisation if you want "Society for Animal
   Safety" shown as the seller. That needs a D-U-N-S number.
2. At developer.apple.com > Identifiers, register the App ID `org.sasindia.app` with
   **Push Notifications** turned on. Under Devices, register one iPhone; Xcode needs one to sign.
3. In App Store Connect, create a new app with that ID.
4. In App Store Connect > Users and Access > Integrations, create an API key with the Admin role.
5. In GitHub, Settings > Secrets and variables > Actions, add `APPLE_TEAM_ID`, `ASC_KEY_ID`,
   `ASC_ISSUER_ID` and `ASC_KEY_P8` (the full text of the .p8 file). Never commit the key.
6. Actions > Build iOS app > Run workflow, and tick "Send this build to TestFlight".
   The build number goes up by itself. For a new version, raise `MARKETING_VERSION` in Xcode.

## New case alerts
1. In the existing Firebase project (`sas-india-app`), add an iOS app with bundle ID
   `org.sasindia.app`. Put `GoogleService-Info.plist` in `ios/SASIndia/`.
2. At developer.apple.com > Keys, create an APNs key. Upload it in Firebase >
   Project settings > Cloud Messaging.
3. The website's message needs an `apns` part. Android ignores it, and iPhones show nothing
   without it. In `alertAdminsNewCase()`:

```js
await getMessaging().send({
  topic: "new-cases",
  data: { type: "new_case" },
  android: { priority: "high", ttl: 24 * 60 * 60 * 1000 },
  apns: {
    headers: {
      "apns-priority": "10",
      "apns-expiration": String(Math.floor(Date.now() / 1000) + 24 * 60 * 60),
    },
    payload: {
      aps: {
        alert: { title: "New case registered", body: "Open the admin panel to view it." },
        sound: "default",
      },
    },
  },
});
```

As on Android, never put names, numbers or case details in the message.
Alerts must be tested on a real iPhone.

## Test on a real iPhone before submitting
1. Report a case through to payment. **Record the video**: iPhones record MP4, not WebM, so
   the website's recorder and upload must accept MP4.
2. Pay with GPay, PhonePe, a card and net banking. If UPI apps are not offered, ask your web
   developer to set Razorpay's `webview_intent: true` when the user agent contains `SASIndiaApp`.
3. Donate, from the home screen, the tab, and a donate link inside a website page.
   All three should open Safari.
4. Sign in as admin, receive an alert, tap it, then log out.
5. Refuse the camera once, and try aeroplane mode.

## App Store review
- **Biggest risk: guideline 4.2**, which rejects apps that are little more than a website.
  In the review notes, explain the native parts (home screen, in-page video recording,
  staff alerts), and be ready to add more native features if asked.
- Give the reviewer an admin demo login that shows **dummy cases only**.
- Explain in the notes that the case fee pays for a real-world service, so it uses Razorpay
  and not Apple's in-app purchase (guideline 3.1.3(e)).
- Privacy policy: https://sasindia.org/policies/privacy. In App Privacy, declare name, email,
  phone, address, payment details, video, audio, case details and device ID, linked to the
  person and not used for tracking. Also declare PAN under "Other Data". Keep this in step with
  `SASIndia/PrivacyInfo.xcprivacy`.

## Where to change things
- Links, lists, phone and email: `SASIndia/Site.swift` (colours are at the bottom)
- Tabs, opening screen and admin login: `SASIndia/MainController.swift`
- Payment, pop-ups, camera and downloads: `SASIndia/WebPane.swift`
- `UIDesignRequiresCompatibility` in `Config/Info.plist` keeps the solid navy tab bar under
  Xcode 26. Newer Xcode versions may ignore it, so check the tab bar colours after upgrading.
