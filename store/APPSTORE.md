# Buccanet on the App Store

The iPhone app and the Mac app ship as one App Store app with universal purchase, under the Apple Developer account of EMMANUEL MANAGEMENT SAS (Team ID `77W88N7P38`). Both targets use the bundle identifier `chat.buccanet`. This page holds the owner's steps in App Store Connect, the answers to its questionnaires, the commands that archive and upload the apps, and what is still pending. The listing copy lives in [METADATA.md](METADATA.md).

## In the Apple Developer account

1. **Bundle identifier.** `chat.buccanet`, registered for every platform, with the Push Notifications capability (P4, December 2026): a push from the Buccanet push gateway wakes the closed app with a generic alert, and the app shows what arrived once opened. `store/signing.mjs` adds the capability and makes the App Store profiles again. On 10 December 2026 `node store/signing.mjs` added the capability and made the profiles again, and the APNs authentication key `F29JFY37DS` (Sandbox and Production, team scoped) went to the push gateway on the VPS, with its file sealed in `~/.secrets/vps/buccanet/`. The nutrition labels stay as they are: Device ID, not linked, for App Functionality, covers the push token. The privacy policy describes the pushes since that day. The Keychain item keeps no access group, and the Mac app's other entitlements (App Sandbox, outgoing network connections) need no capability.
2. **Certificates.** The Apple Distribution certificate signs both apps. The Mac Installer Distribution certificate (`3rd Party Mac Developer Installer`) signs the Mac package. Both keys sit in the signing keychain named by `SIGNING_KEYCHAIN` in `~/.config/appstoreconnect/.env`, and their files in `~/.config/appstoreconnect/signing/`.
3. **Profiles.** `Buccanet App Store iOS` and `Buccanet App Store Mac`, App Store profiles on the Apple Distribution certificate.

`node store/signing.mjs` registers the bundle identifier, creates the installer certificate from `signing/installer.csr` when none is valid, creates the two profiles and installs them where Xcode reads them. Each step leaves what already exists as it is, so the script runs again once a certificate or a profile expired (November 2027).

## The owner's steps in App Store Connect

1. **App record.** My Apps, New App, platforms iOS and macOS, name `Buccanet`, primary language English (U.S.), bundle identifier `chat.buccanet`, SKU `buccanet`, full access.
2. **App Information.** Category Social Networking, secondary Productivity. Content rights: the app shows no third party content. Age rating: the answers of [METADATA.md](METADATA.md#age-rating-answers).
3. **App Privacy.** Privacy policy URL https://buccanet.com/privacy, then the data types of [METADATA.md](METADATA.md#app-privacy-nutrition-labels): Device ID and Other User Content (reports), for App Functionality, not linked to the person, no tracking.
4. **Encryption documentation.** App Information, App Encryption Documentation: upload the receipt of the French encryption declaration (below). App Store Connect then gives a compliance code.
5. **Version 0.1.0.** For iOS and for macOS: the copy of [METADATA.md](METADATA.md), the screenshots, the App Review notes with the invite link of the review room, the contact of the reviewer's questions, then the build uploaded by `store/archive.sh`.
6. **Pricing and availability.** Free, in every country but France (below) and mainland China. The version page asked for a Chinese security assessment and a declaration of generated AI content for mainland China, which Buccanet does not hold, so China is off the list: 173 of 175 countries.

## Encryption export compliance

Buccanet encrypts messages with MLS (RFC 9420) through OpenMLS, with standard algorithms (X25519, Ed25519, AES-GCM, SHA-256, HKDF), and reaches the relay over HTTPS. The MLS code runs inside the app, outside the encryption Apple's systems provide.

1. **What Apple asks.** An app that uses only the system's encryption is exempt and needs no documents. An app that implements "an industry standard algorithm, not provided within the Apple operating system" uploads its French encryption declaration, "only required if you're distributing your app on the App Store in France" (https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/). The Info.plist key `ITSAppUsesNonExemptEncryption` is YES for non exempt encryption, with `ITSEncryptionExportComplianceCode` beside it (https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption).
2. **United States.** A messenger built on standard cryptography for the general public is a mass market item under Note 3 to Category 5 Part 2 (ECCN 5D992.c). Since the rule of 29 March 2021, mass market end items need no classification request. The self classification report of 15 CFR 740.17(e)(3) covers mass market components and executable software, and its definition excludes "complete binary images of the software running on an end item" (https://www.law.cornell.edu/cfr/text/15/740.17, https://www.jonesday.com/en/insights/2021/04/commerce-reduces-requirements-relating-to-massmarket-encryption-items-and-publicly-available-software). Buccanet files no report. Counsel or BIS confirms this reading if the stakes require it.
3. **France.** Supplying a means of cryptology that does more than authentication or integrity needs a prior declaration to the Prime Minister, filed with ANSSI (Loi pour la confiance dans l'économie numérique, article 30 III, https://www.legifrance.gouv.fr/loda/article_lc/LEGIARTI000006421577). None of the exemptions of annex 1 of décret 2007-663 covers end to end messaging with AES and X25519 (https://www.legifrance.gouv.fr/loda/id/JORFTEXT000000646995). The supplier files it, here EMMANUEL MANAGEMENT SAS, online with a Kbis and the technical description, and ANSSI has one month to answer (https://demarche.numerique.gouv.fr/commencer/declaration-relative-a-un-moyen-de-cryptologie). The declaration covers Apple as an intermediary (décret 2007-663, article 6).
4. **Without France.** The owner chose to leave France out of the App Store countries, so no declaration is filed. For an app with standard algorithms that is not distributed in France, App Store Connect asks for no document and records the build as using no non exempt encryption. Its API refuses an encryption declaration in that case. On 6 December 2026 App Store Connect answered build 25 that way: standard algorithms, not distributed in France.
5. **The key in project.yml.** Both targets set `ITSAppUsesNonExemptEncryption` to false, the value App Store Connect recorded, so it asks no export compliance question for later builds.
6. **France later.** Distributing in France needs the declaration to ANSSI (point 3), its receipt in App Store Connect, then `ITSAppUsesNonExemptEncryption: true` with the `ITSEncryptionExportComplianceCode` App Store Connect issues. App Store Connect refuses a build with true and no code (error 90592).

## Archive, export and upload

Needs Xcode, the core in `Core/` (`./build-core.sh`) and XcodeGen.

```
node store/signing.mjs                 # once, and again when a certificate or a profile expires
store/archive.sh all --validate        # archive, export, and have App Store Connect check both files
store/archive.sh all --upload          # archive and upload both apps to App Store Connect
store/archive.sh ios                   # one platform, exported to store/build/export-ios
```

1. The script builds Release, which talks to the production relay https://app.buccanet.com (`BUCCANET_RELAY_URL` of the Release configuration in project.yml, written into the Info.plist as `BuccanetRelayURL`). It stops when the archive names another relay or misses its privacy manifest.
2. The version is `MARKETING_VERSION` of project.yml (0.1.0). The build number is the count of commits on HEAD. `BUILD_NUMBER=<n>` overrides it to upload the same commit again.
3. The archives, exports and logs go to `store/build/`, which git ignores.
4. On 6 December 2026, build 19 archived and exported for both platforms: `Buccanet.ipa` for the iPhone and `Buccanet.pkg` for the Mac (Apple silicon and Intel). App Store Connect validated both files after the encryption key left the Info.plist.

## Privacy manifest

`Shared/PrivacyInfo.xcprivacy` goes into both apps. It declares no tracking, the Device ID and the content of reports collected for app functionality, UserDefaults (reason CA92.1, the appearance preset) and the file timestamp APIs (reason C617.1). The Rust core links `fstat` on the iPhone and `stat`, `fstat`, `fstatat` and `lstat` on the Mac, which Rust's standard library calls on files it reads in the app's container. After a change of the core, list the symbols of the archived app again and compare them with Apple's list of required reason APIs (https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api):

```
xcrun nm -u store/build/Buccanet-ios-*.xcarchive/Products/Applications/Buccanet.app/Buccanet | grep -E '_(f?stat|lstat|fstatat|f?statv?fs|getattrlist|mach_absolute_time)'
```

## Screenshots

`store/screenshots/` holds the captures. Git ignores the folder, since images are rebuilt and never committed.

1. **iPhone:** App Store Connect requires the iPhone with Dynamic Island, medium display, at 1206 × 2622 pixels or 1179 × 2556 (https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications). `store/screenshots/iphone-pro/` holds the iPhone 18 Pro simulator's screens: the room list, a conversation where people and an agent talk with the agent's step, Contacts, and Add a friend with the QR code.
2. **Mac:** App Store Connect requires 16:10 screenshots (1280 × 800 up to 2880 × 1800). `store/screenshots/mac/` holds three at 2880 × 1800, in light appearance: the conversation with the room list, Contacts, and Add a friend.
3. **Names:** the agent of the screens is called Scout, so no screenshot shows another company's brand.

## The review room

The room `App Review` on the production relay lets anyone with its invite link in at once. Its only permanent member is `Buccanet guide`, a bot that `bucca serve-guide` runs in the `guide` service of `buccanet-web/vps/compose.yaml`. It answers every message a person writes there within a few seconds: a welcome on the first message, then a short tip on each later one. It removes members who stay quiet for 7 days. `buccanet/docs/CLI.md` describes the command.

An invite link lasts 7 days. Before each submission, print a fresh one on the VPS and paste it into the App Review notes of [METADATA.md](METADATA.md#app-review-notes):

```
ssh vps "su - buccanet -c 'docker exec buccanet-guide-1 bucca serve-guide --profile guide --print-link'"
```

## What App Review asks of a chat app

1. **Report** (Guideline 1.2): Report sits beside Block on a member and on a contact, and Report message in a message's context menu. The report reaches the maintainers by email and in the relay's store, and they answer within 24 hours.
2. **Block** (Guideline 1.2): on a member and on a contact.
3. **Delete this device** (Guideline 5.1.1(v)): at the foot of Profile. The device leaves every room, the relay forgets it, and the app erases its keys.
4. **Terms and privacy:** onboarding links the Terms of Use, and Profile links the Terms of Use and the Privacy Policy.
5. **Contact:** hello@buccanet.com on https://buccanet.com.

## Pending

1. **Mac check of Report and Delete this device.** Both run on the iPhone simulator against a local relay (report stored and emailed, device deleted); the Mac app builds with them, and its screens wait for a check by hand.
2. **Review.** On 6 December 2026 version 0.1.0 (build 25) went to App Review for iOS and for macOS. App Store Connect asked first for the content rights declaration, answered as no third party content. The iPhone app went on sale. App Review refused the Mac app on 9 December 2026 under Guideline 2.3.10 (the description named Android) and Guideline 4 (no menu item opened the main window again).
3. **Version 0.2.0.** On 10 December 2026 build 35 (push, the Window menu and the description without Android) went to App Review: a new version 0.2.0 for iOS with its What's New, and the refused Mac version renamed 0.2.0 and sent again through its open review submission, whose refused item the API marks resolved first. Apple's push has not yet reached a signed build: TestFlight's build 35 on an iPhone or a Mac is the first place to see it.
4. **Version 0.3.0.** On 14 December 2026 the iPhone app 0.2.0 (build 35) was on sale, and the Mac app 0.2.0 (build 35) had waited for review since 10 December. Build 82 (core f621179) went up for both. The iPhone app got a new version 0.3.0 with its What's New from [METADATA.md](METADATA.md#whats-new-in-030) and went to App Review in submission 31dea30e-e58e-45d3-8fb5-d2c3056caa8b. A platform holds one version in progress, so the Mac submission bae1640a-1b32-4c8e-99bb-78fb1ec4bfa5 was cancelled, which turned its version to Developer Rejected; the version was renamed 0.3.0, took build 82 and went to App Review in submission dc7f15ce-19a9-40fa-bb2d-71a576a3233f. The Mac app has never been on sale, so App Store Connect refuses a What's New for it. Both review notes carry an invite link printed that day, valid until 21 December 2026.
