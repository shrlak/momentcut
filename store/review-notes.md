# App Review notes — Moment Cut

Paste the block below into App Store Connect › App Review Information › Notes (limit 4,000 characters; `python3 store/check.py` counts them). Rewritten on 2026-12-30 for the native app in `apple/`. The button names are those of the app in English; the app opens in English when the device is in English. Replace every `{{…}}`.

```
WHAT THE APP DOES
Moment Cut is a 4-cut photo booth for iPhone, iPad and Mac. Pick a frame, take a few photos, keep the best ones, decorate, then save, share or print. The app is written in SwiftUI. It is in Korean and English (Settings › Language).

SIGN-IN
Shooting, decorating, saving, sharing and QR transfer need no account. Event mode, online albums, and getting, liking, reviewing, reporting or uploading frames in the Frame market need a sign-in with Google or Kakao. The demo account is in the Sign-In Information fields above. An account can be deleted in Settings › Account › Delete account.

NO CAMERA? (Simulator, or permission denied)
Shoot › choose a frame › the camera screen offers "Try without a camera". A drawn demo picture replaces the camera, so the whole flow can be tested.

PERMISSIONS, each asked the first time it is needed
- Camera: taking photos.
- Microphone: only a voice or video "Message in the photo", and the voice shutter (say "cheese"). The session video has no sound from the surroundings.
- Speech recognition: the voice shutter. On the device where supported.
- Location: only "Use my location" for the weather stamp, rounded to about 1 km.
- Calendar (add only): a reminder for a time capsule.
- Photos: saving, and putting strips into an album.
- Local network: a direct connection to the other device.

PURCHASES
basic_monthly and pro_monthly (auto-renewable, 1 month, one group), pass_event_7d (non-renewing, 7 days), custom_frame (consumable, one saved frame each). See them in Settings › Plans, or tap a locked frame, sticker or function. Prices, periods, renewal terms, Restore purchases, Terms and Privacy Policy are on that screen.
Free: everything needed for a finished strip, with a small mark and half of the frames and stickers. Basic: no mark, all frames and stickers. Event pass: also logo frames, Event mode and guests' phones. Pro: everything, also shooting with a friend far away, Relay 4-cut, Phone as remote and albums.

HOW TO TEST THE SHARED FUNCTIONS (tab "Together")
1. Shoot with a friend far away (Pro; the invited person joins free). Tap "Create a room": a 6-digit code, a QR and a link appear. The second device can be another iPhone, iPad or Mac, or a computer browser at https://shrlak.github.io/momentcut/. Both people appear in front of one shared background. Video only, no sound. Either side can leave at any time. Recording of the whole flow: {{DUO_DEMO_VIDEO_URL}}
2. Shoot on guests' phones (Event pass). Scan the QR with any phone; the web page opens and the photos arrive in the app.
3. Event mode (Event pass, signed in). Set a 4-digit lock number. The booth starts over for each guest; the number is needed to end it.

USER-GENERATED CONTENT
Frames › Market shows frames uploaded by users. Each frame has Report (with a reason) and "Hide this seller". A frame with 5 reports is hidden automatically until we have looked at it, and we can remove frames and block accounts. Uploaders accept terms that forbid offensive or infringing content. Contact: Settings › Support.
Rooms, relays, messages, gift links and online albums open only with a code or link the user hands out. There is no matching with strangers and no public chat.

PRIVACY AND NETWORK
Photos are made and kept on the device. Only what a user uploads (online album, relay, message, gift link, market frame) is stored on our server (Cloudflare) for a limited time. QR transfer and shooting together go from device to device over WebRTC, encrypted; a relay may pass on the encrypted packets. Purchases are verified by RevenueCat. No ads, no analytics, no tracking.

Contact: {{CONTACT_EMAIL}}
```

## Notes for the owner (not for Apple)

- **`{{CONTACT_EMAIL}}`**: the support address that is on `support.html`.
- **Demo account**: App Review must be able to try the functions that need a sign-in (Guideline 2.1). Make a Google account only for this, without two-step verification, sign in once in the app, and write the address and password into *App Review Information › Sign-In Information*. Never into this repository: it is public.
- **Plans for the reviewer**: purchases in the sandbox cost nothing, so the reviewer can buy each plan. Nothing can be bought until the RevenueCat key is in the app and the products exist (`store/app-store.md`, part 6).
- **`{{DUO_DEMO_VIDEO_URL}}`**: record both screens and upload the video as unlisted, or attach it under *App Review Information › Attachment*.
- **Sign in with Apple** (Guideline 4.8): the app offers Google and Kakao and not Apple. App Review may refuse the app for this.
- **User-generated content** (Guideline 1.2) asks for a filter, a way to report, a way to block, and a contact. The app has reports, hiding a seller, hiding after 5 reports, and the support page. Somebody has to look at the reports soon after they arrive; Apple's reviewers ask about that.
- **Buying without an account** (Guideline 5.1.1(v)): works. Without a sign-in the purchase belongs to a random ID, and Restore purchases brings a subscription back.
