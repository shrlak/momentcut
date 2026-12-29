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
    MomentPlatform         camera, Photos, printing, StoreKit, Vision (Apple only)
    MomentLive             live connection between two devices (Apple only)
  tools/                   checks that run without a Mac
```

**Design and function are separate.** A screen reads one model and calls its functions; it contains no server call, no file and no rule.
A model does not know how it is shown. So a design change touches `MomentCut/Design` and `MomentCut/Screens` only, and a function
change touches `MomentKit` only. The designer works in Figma (`design/`), see `design/README.md`.

`MomentEngine`, `MomentServices` and `MomentFeatures` use no Apple-only code. They build and are tested on Linux too:

    cd apple/MomentKit && swift test

`FUNCTIONS.md` lists every function of the website and where it is in this app.
