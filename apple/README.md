# Moment Cut for iPhone, iPad and Mac (SwiftUI)

```
apple/
  MomentCut.xcodeproj      open this in Xcode
  MomentCut/
    Design/                colours, type, spacing, shared controls  ← design code
    Screens/               one folder per section, only layout      ← design code
    App/                   start of the app, navigation
    Resources/             icon, fonts, permission texts
  MomentKit/               function code (Swift package)
    MomentEngine           draws frames, stickers, cards, GIFs; music
    MomentServices         server, login, storage, settings
    MomentFeatures         one model per screen: what the screen shows and can do
    MomentPlatform         camera, Photos, printing, StoreKit, Vision, friends (Apple only)
  tools/                   checks that run without a Mac
```

**Design and function are separate.** A screen reads one model and calls its functions; it contains no server call, no file and no rule.
A model does not know how it is shown. So a design change touches `MomentCut/Design` and `MomentCut/Screens` only, and a function
change touches `MomentKit` only. The designer works in Figma (`design/`), see `design/README.md`.

`MomentEngine`, `MomentServices` and `MomentFeatures` use no Apple-only code. They build and are tested on Linux too:

    cd apple/MomentKit && swift test

`FUNCTIONS.md` lists every function of the website and where it is in this app.

## Languages

The app has 16 languages; at first it takes the device's, and 설정 › 언어 changes it. Every text in the code is Korean, `L("촬영 시작")`; the others are in
`MomentKit/Sources/MomentServices/Resources/<language>.json`, the questions of the system (camera, microphone …) in `MomentCut/Resources/<language>.lproj`.

- A new text: Korean in the code, English in `tools/strings/new.json`, then `node tools/strings/make-en.mjs`. Until it is translated, the other languages show the English.
- `node tools/strings/languages.mjs` says what is missing in each language; its first lines say how to translate and take over the rest.
- The ready-made words on the photos (titles, dates), the gift file, the website and the server know Korean and English only (`AppLanguage.printed`).
- Asta Sans has no letters like é, ş or я. So every language but Korean and English is shown in the system's font (`Design/Theme.swift`).
- `tools/show.sh iphone-de …` takes the pictures of the screens in German; any language code works.

Two devices meet over WebRTC (package `stasel/WebRTC`, version fixed in `MomentKit/Package.swift`), with the same messages as the website.
`swift run peer-check ../../lib/peerjs.min.js <folder>` lets two devices really connect, app with app and app with the website (needs a Mac with Chrome).

## Before the App Store

Things that only the owner of the account can do or decide:

- **RevenueCat**: put the public key into `BillingService.revenueCatKey`. Without it nothing can be bought.
- **App Store Connect**: create the products of `store/app-store.md` and switch on In-App Purchase for `com.shrlak.momentcut`.
- **Texts, privacy answers, age rating**: ready to paste in `store/app-store.md`, the notes for App Review in `store/review-notes.md`, every step in
  `store/checklist.md`. Part 4 of the first one and `Resources/PrivacyInfo.xcprivacy` say the same; change both together.
- **Encryption**: `ITSAppUsesNonExemptEncryption` is `false` in `Config/Info.plist`. WebRTC brings its own copy of the standard encryption
  (DTLS and SRTP), so this is right as long as the app is not offered in France. The first release leaves France out (`store/app-store.md`, part 5).
- **Links**: links to `shrlak.github.io/momentcut` open the website. For the app to take them it needs the entitlement "Associated Domains", and the file
  `.well-known/apple-app-site-association` at the root of `shrlak.github.io`. Links that begin with `momentcut://` work already.
- **Sign in with Apple** is off. App Review may ask for it, because the app offers Google and Kakao (rule 4.8).
- **Signing**: choose your team in Xcode, target MomentCut › Signing & Capabilities. The Mac app runs in the sandbox with the permissions of
  `Config/MomentCut-macOS.entitlements`; `tools/show.sh mac` walks through every screen in that sandbox. A new function of the Mac app that uses
  something new of the computer (a folder, a device) needs its permission there.
