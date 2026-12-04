# Firefox iOS on Gecko: Results

Verified evidence per milestone, newest at the bottom. Each entry: date, what was
built, exact commands, what worked, what didn't, screenshots (saved in this
folder). See `PLAN.md` for the milestone definitions.

## Setup (2026-11-06)

- Forked `mozilla-mobile/firefox-ios` to `eaglstun/firefox-ios`, cloned blobless to
  `~/Documents/dev/firefox-ios`, branch `gecko-engine`, remote `upstream` added.
- Cloned Gecko source (`mozilla-firefox/firefox`, blobless) to
  `~/Documents/dev/mozilla-firefox`, and `minh-ton/reynard-browser` to
  `~/Documents/dev/reynard-browser` for reference.
- Toolchain at setup: Xcode 27.0 (27A266a); upstream README asks for 27.1.
  xcodegen is installed; upstream's `fxios` CLI is not.
- Nothing built yet.

## M0 attempt 1: blocked (2026-11-06)

Neither app builds unmodified with Xcode 27.0. Stopped here per PLAN.md.

- Toolchain: Xcode 27.0 (27A266a), Swift 6.4 (swiftlang-6.4.0.34.1), iOS Simulator SDK 27.0.
  Simulator: iPhone 17 Pro (80EE4CC0-6644-43B1-AB10-393347B3A114).
- Bootstrap: `sh ./bootstrap.sh` succeeded in 16 s and left the tree clean.
  (`fxios` was not installed; the bootstrap skill wants it from a brew tap. Skipped, because it's a new system tool.)
- Build command (both apps, run from the repo root):
  `xcodebuild -project <proj> -scheme <scheme> -destination 'platform=iOS Simulator,id=80EE4CC0-…' -skipMacroValidation -skipPackagePluginValidation build`

**Fennec** (`firefox-ios/Client.xcodeproj`, scheme `Fennec`): failed after 172 s.
The iPhone Duo code uses iOS 27.1 SDK symbols (`UIVerticalBarBehavior`,
`UITraitCollection.verticalBarEdge`, `systemTraitsAffectingVerticalBarEdge`) inside
`#if compiler(>=6.4)` plus `@available(iOS 27.1, *)`. Xcode 27.0 already ships Swift 6.4,
so the compiler gate passes, but the 27.0 SDK doesn't have the symbols. 6 Swift files reference them
(the errors were in `BrowserViewController.swift` and `RustFxA/FxAWebViewController.swift`).
This is the Xcode 27.1 requirement.

**SampleBrowser** (`SampleBrowser/SampleBrowser.xcodeproj`, scheme `SampleBrowser`): failed after 46 s.
This failure is unrelated to the Xcode version. SampleBrowser has fallen behind BrowserKit's ToolbarKit:
`AddressToolbarState` now takes `borderConfiguration:` instead of `borderPosition:`,
`CompactBrowserAddressToolbar` no longer exists, and `RootViewController` no longer
satisfies `AddressToolbarDelegate`. It needs source fixes on any Xcode version.

## M0: done (2026-11-06)

Both apps build and load a live page in the iOS Simulator on Xcode 27.2. Fennec needed no
source changes. SampleBrowser needed a catch-up fix (below).

- Toolchain: Xcode 27.2 (27B52), Swift 6.4.2 (swiftlang-6.4.2.1.9), iOS Simulator SDK 27.2.
  Simulator: iPhone 18 Pro, iOS 27.0 runtime (24A434), `632AEFF1-AFF8-44B0-A707-1BFD55CCCDEF`.
- Xcode upgrade fallout:
  - Fennec's `ModifiedCopy` macro failed with "Unable to resolve Swift module dependency …
    'SwiftSyntax'" because the build products came from Swift 6.4. Deleting
    `DerivedData/Client-*/Build` (packages kept) fixed it.
  - Simulator.app is missing from this Xcode 27.2 install. It isn't in
    `Contents/Developer/Applications`, and Spotlight can't find it anywhere. The sims run
    headless; screenshots come from `simctl io` or XCUITest.
  - The first `simctl` call after the upgrade ran the first-launch component install itself.
- Build command (from the repo root, scheme `Fennec` / `SampleBrowser`):
  `xcodebuild -project <proj> -scheme <scheme> -destination 'platform=iOS Simulator,id=<udid>' -skipMacroValidation -skipPackagePluginValidation build`
  - Fennec, cold (empty `Build/`, cached packages and compilation cache): 182 s. Built
    for the iOS 26.5 sim, installed on the iOS 27.0 one.
  - SampleBrowser, incremental after the fix: under 10 s.

**SampleBrowser** (commit `e7ce2128e`): updated to the current ToolbarKit API. It now uses the
single `RegularBrowserAddressToolbar`, the `borderConfiguration` it now requires, the new
delegate method, and the `moreHorizontalRound` menu icon. It also gained a
`-SampleBrowserStartURL <url>` launch argument:
`xcrun simctl launch <udid> org.mozilla.ios.SampleBrowser -SampleBrowserStartURL 'https://…'`.
Two cosmetic glitches remain in its address bar: a blank white square left of the URL, and a
clipped icon above the bar. They don't block M2.
Screenshot: `m0-samplebrowser.png`.

**Fennec**: unmodified, loaded through `fennec://open-url?url=…`. iOS 27 shows an "Open in
Fennec?" prompt for every `simctl openurl`, and with no Simulator window nothing can tap it.
That's the reason `SimDriver/` exists: a standalone XCUITest project (xcodegen, not part of any
upstream project) that launches an app, opens a URL, taps the system prompt, and saves a
screenshot. The Fennec run uses the UI-test launch flags (`FIREFOX_TEST`,
`FIREFOX_SKIP_INTRO`, …) to skip onboarding. Usage is in the header of
`SimDriver/UITests/OpenURLTest.swift`; the exact command is below.
Screenshot: `m0-fennec.png`.

```
cd gecko-port/SimDriver && xcodegen generate
TEST_RUNNER_DRIVER_BUNDLE=org.mozilla.ios.Fennec \
TEST_RUNNER_DRIVER_ARGS="FIREFOX_TEST FIREFOX_CLEAR_PROFILE FIREFOX_SKIP_INTRO FIREFOX_SKIP_WHATS_NEW FIREFOX_SKIP_ETP_COVER_SHEET FIREFOX_SKIP_CONTEXTUAL_HINTS FIREFOX_SKIP_TERMS_OF_USE SKIP_DEFAULT_BROWSER_ONBOARDING SKIP_APPLE_INTELLIGENCE DISABLE_ANIMATIONS" \
TEST_RUNNER_DRIVER_URL='fennec://open-url?url=https%3A%2F%2Fen.wikipedia.org%2Fwiki%2FGecko_(software)' \
TEST_RUNNER_DRIVER_SHOT=$PWD/../m0-fennec.png \
xcodebuild test -project SimDriver.xcodeproj -scheme SimDriver -destination 'platform=iOS Simulator,id=<udid>'
```

## M1: done (2026-11-06)

Gecko built from source for the iOS Simulator. Mozilla's GeckoTestBrowser renders a live page
with it. No Firefox iOS code was involved, and Gecko itself needed no patches.

- Gecko source: `mozilla-firefox` `main` @ `d9bd6be9a67e`, unmodified.
- Mozconfig: `gecko-port/mozconfig-ios-sim`:
  ```
  ac_add_options --enable-application=mobile/ios
  ac_add_options --target=aarch64-apple-ios-sim
  mk_add_options MOZ_OBJDIR=@TOPSRCDIR@/obj-ios-sim
  ```
  (`aarch64-apple-ios-sim` is already the default on Apple Silicon; it's spelled out so nobody
  has to know that.)
- Toolchain:
  - configure fetched Gecko's own clang etc. into `~/.mozbuild`; no `mach bootstrap` run.
  - Rust: Gecko main requires at least 1.95.0, and the machine default is stable 1.94.1. I
    installed `1.95` side by side (`rustup toolchain install 1.95 --profile minimal --target
    aarch64-apple-ios-sim`) and pinned it to the checkout with `rustup override set 1.95`. The
    default toolchain is unchanged.
- Commands, from `mozilla-firefox/`:
  - `MOZCONFIG=…/gecko-port/mozconfig-ios-sim ./mach --no-interactive configure`, 43 s.
  - `MOZCONFIG=… ./mach --no-interactive build`, **887 s (14 m 47 s)** wall time. It was a clean
    build with 216 compiler warnings and no errors. The Mac swapped heavily (about 50 GB of
    swap-in), and the iPhone simulator shut itself down partway through.
- Output:
  - **Objdir 17 GB.**
  - `dist/bin/XUL` is a 248 MB arm64 Mach-O dylib, alongside the NSS, mozglue, codec and
    lgpllibs dylibs.
  - `dist/include/GeckoView/` holds `GeckoViewSwiftSupport.h` and `IOSBootstrap.h`.
- GeckoTestBrowser, from `mobile/ios/GeckoTestBrowser/`, built in 14 s:
  ```
  xcodebuild -project GeckoTestBrowser.xcodeproj -scheme GeckoTestBrowser \
    -destination 'platform=iOS Simulator,id=632AEFF1-…' \
    CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_STYLE=Manual \
    GECKO_TOPOBJDIR=…/mozilla-firefox/obj-ios-sim build
  ```
  - Ad-hoc signing replaces Mozilla's team ID.
  - `GECKO_TOPOBJDIR` is set explicitly. Otherwise `GeckoView/AddGecko.sh` asks `mach environment`
    for the objdir, and mach doesn't know our `MOZCONFIG`.
  - The app is 327 MB. It's a BrowserEngineKit host app with Networking, Rendering and
    WebContent `.appex` extensions; Gecko's XUL is embedded via `GeckoView.framework`.
- Run: SimDriver typed `https://en.wikipedia.org/wiki/Gecko_(software)` into the search bar.
  That needed a fix: GeckoTestBrowser's bar is a `UISearchBar`, which XCUITest reports as a
  `searchField`, so `DRIVER_TYPE` now matches text and search fields.
  The page rendered fully: text, links, infobox and logo.
  Screenshot: `m1-geckotestbrowser.png`.
- Observations for M2:
  - GeckoTestBrowser's `UI/RootViewController.swift` is a sibling of SampleBrowser's (same
    `browse(to:)`, same structure), loading through `geckoview.session?.load(_:)`.
  - Its Swift `GeckoView` layer (`GeckoView/*.swift`: `GeckoSession`, `ProgressDelegate`,
    `EventDispatcher`, …) is what `GeckoEngine` will adapt.

## M2: done (2026-11-06)

SampleBrowser runs on Gecko through the `WebEngine` protocols. It loads Wikipedia, follows a
link and goes back. The proof page reports Gecko; the same page in stock SampleBrowser
reports WebKit. Code: commit `9dfff0af7`.

**Proof** (simulator: iPhone 18 Pro, iOS 27.0; run by `SimDriver` `EngineProofTest`):

| Step | Gecko build | Screenshot |
| --- | --- | --- |
| Load `https://en.wikipedia.org/wiki/Gecko_(software)` | renders fully | `m2-gecko-1-site.png` |
| Load `gecko-port/proof/engine.html` | **GECKO**; `CSS.supports("-moz-appearance","none")` = `true`; UA `Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X; rv:162.0) Gecko/162.0 Firefox/162.0` | `m2-gecko-2-engine.png` |
| Tap "Follow this link" | "Second page"; the server logged `GET /second.html` | `m2-gecko-3-followed.png` |
| Native Back button | back on the engine page; Forward becomes enabled | `m2-gecko-4-back.png` |
| Control: stock SampleBrowser, same page | **NOT GECKO**; `CSS.supports` = `false`; UA `AppleWebKit/605.1.15` | `m2-webkit-2-engine.png` |

**Code layout:**
- `BrowserKit/Sources/GeckoEngine/`: `GeckoEngine`, `GeckoEngineSession`, `GeckoEngineView`.
  - This folder is not a SwiftPM target. It's compiled as a static library by the Gecko project
    below, because it needs `GeckoView`, which only exists after a Gecko build.
  - It has to be its own module. SampleBrowser declares its own `NavigationDelegate` protocol,
    which shadows GeckoView's inside the app module. And `GeckoView.NavigationDelegate` can't
    be written out in full, because `GeckoView` resolves to the class, not the module.
- `gecko-port/SampleBrowserGecko/project.yml` (xcodegen) builds:
  - **SampleBrowserGecko** (`org.eaglstun.geckoport.SampleBrowserGecko`): SampleBrowser's own
    sources with `GECKO_ENGINE` set. `App/` replaces the two files that assume UIKit owns
    launch.
  - **GeckoEngine**, the static library.
  - **GeckoView.framework**, compiled from Gecko's `mobile/ios/GeckoTestBrowser/GeckoView/` by
    path, with `AddGecko.sh` copying `XUL` and the dylibs out of the objdir.
  - **WebContent, Networking, Rendering** ExtensionKit extensions, compiled from Gecko's sources by
    path, with our own entitlements and bundle IDs.
- Upstream edits:
  - `SampleBrowser/…/EngineProvider.swift`: +7 lines, `#if GECKO_ENGINE`.
  - New file `WebEngine/Gecko/BrowserURL+ExternalEngine.swift`, a public `engineURL`, because
    `BrowserURL.url` is internal. It has a new test, `BrowserURLExternalEngineTests`, which
    passes.
- Unchanged and verified after M2: `SampleBrowser.xcodeproj` builds on WebKit (the control
  run above), and Fennec builds (135 s).
- SwiftLint 0.65.0 (pinned) is clean on all new and changed files.

**Findings:**
- **Gecko owns the process.**
  - `GeckoRuntime.main` runs `XRE_main`, which calls `UIApplicationMain(…, @"AppShellDelegate")`,
    so the app's own `AppDelegate` never becomes the delegate. Scenes still come from
    Info.plist.
  - SampleBrowser's `DependencyHelper` calls `fatalError` unless `UIApplication.shared.delegate`
    is its `AppDelegate`. So the Gecko build replaces `AppDelegate.swift` and
    `DependencyHelper.swift` with versions in `App/` that run off
    `didFinishLaunchingNotification`.
  - **M3 will hit the same thing in Fennec, which has a much bigger `AppDelegate`.**
- **Loads sent right after `GeckoSession.open()` are dropped.** `GeckoEngineSession` holds them
  until Gecko reports its first location (about:blank), then sends them.
- **The extensions need `@executable_path/../../Frameworks` in their runpath** to find
  `GeckoView.framework` inside the host app. Without it, WebContent dies at launch ("Library
  missing"), and Gecko logs `Failed to launch tab subprocess` and never fetches anything.
- **iOS also requires version keys in each extension's Info.plist** (`MARKETING_VERSION`,
  `CURRENT_PROJECT_VERSION`). Without them, install fails with "Invalid placeholder attributes".
- **A static library that imports WebEngine needs**
  `-Xcc -fmodule-map-file=$(GENERATED_MODULEMAP_DIR)/GCDWebServers.modulemap` and explicit modules
  turned off, or it can't resolve WebEngine's ObjC dependency.
- **`WebEngine` isn't engine-neutral yet** (an M3 design input):
  - `EngineSessionDependencies` carries `WKWebViewParameters` and `WKReaderModeDelegate`, and
    its fields are internal.
  - `EngineSessionBackForwardListItem.swift` imports WebKit.
  - `URLFormatter` calls `WKInternalURL`.
- **Upstream quirk, not fixed:** `DefaultURLFormatter.handleLocalHost` prefixes `http://`
  to whatever was typed, so typing `http://localhost:…` turns into a search. Type
  `localhost:8765/engine.html` instead.

**What `GeckoEngineSession` doesn't do yet.** These are no-ops, because GeckoView's iOS
embedding doesn't expose them:
- back/forward list items
- `goToHistory`, `restore(state:)`
- find in page
- zoom
- tracking-protection modes, no-image mode
- `scrollToTop`
- clearing data
- popups (`onNewSession` returns nil)

These were wired and seen working: location, title, loading state, progress, and
can-go-back/forward. `reload(bypassCache:)` ignores the flag.

**Reproduce:**
```
python3 -m http.server 8765 --bind 127.0.0.1   # in gecko-port/proof
cd gecko-port/SampleBrowserGecko && xcodegen generate
xcodebuild -project SampleBrowserGecko.xcodeproj -scheme SampleBrowserGecko \
  -destination 'platform=iOS Simulator,id=<udid>' -skipMacroValidation -skipPackagePluginValidation build
xcrun simctl install <udid> <DerivedData>/…/SampleBrowserGecko.app
cd ../SimDriver && xcodegen generate
TEST_RUNNER_PROOF_BUNDLE=org.eaglstun.geckoport.SampleBrowserGecko \
TEST_RUNNER_PROOF_SITE_URL='https://en.wikipedia.org/wiki/Gecko_(software)' \
TEST_RUNNER_PROOF_ENGINE_URL='localhost:8765/engine.html' \
TEST_RUNNER_PROOF_LINK_TAP='0.5,0.567' TEST_RUNNER_PROOF_DIR=<dir> \
xcodebuild test -project SimDriver.xcodeproj -scheme SimDriver \
  -destination 'platform=iOS Simulator,id=<udid>' -only-testing:SimDriverUITests/EngineProofTest
```
The Gecko app needs `mozilla-firefox/obj-ios-sim` from M1. With a warm build, it builds in
about 15 s after a source change.

### M2 rerun on iOS 27.2 (2026-11-06)

The iOS 27.2 simulator runtime was installed after M2, so the same builds were re-run on the
iPhone 18 Pro / iOS 27.2 (`D30C6397-…`):
- SampleBrowserGecko passed all four proof steps: Wikipedia; engine page **GECKO**,
  `CSS.supports` `true`, same `rv:162.0 Gecko/162.0` UA; followed the link; Back.
- Stock SampleBrowser shows **NOT GECKO**, `CSS.supports` `false`.

The committed M2 screenshots are from 27.0; the 27.2 ones were checked and are identical in
content. That run also exposed a harness bug: an empty `PROOF_LINK_TAP` was treated as a
coordinate. `EngineProofTest` now treats empty as unset. 27.2 is the default simulator from now on.

## M3 design (2026-11-06)

`M3-DESIGN.md` is written. No M3 code yet: per the plan it waits for Eric's go-ahead.

What the survey found:
- 97 Client files import WebKit; 146 `.webView` references in 51 files. `TabWebView` *is a*
  `WKWebView`, and features reach the page three ways: web view properties (KVO in BVC),
  the 1,748-line navigation/UI delegate extension, and 15 user scripts installed per tab.
- The user-script channel has no Gecko counterpart on iOS (GeckoView uses WebExtensions for
  that, and none are wired), so every script-based feature is stubbed for M3.
- Gecko's shared GeckoView JS already handles history index, restore state, find in page and
  scroll messages; the iOS Swift layer just doesn't send them. Because our projects compile the
  `GeckoView` framework from Gecko's source folder, Swift files from this repo can add those
  calls without patching Gecko.
- Gecko hard-codes `AppShellDelegate` as the app delegate, which collides with Fennec's
  `AppDelegate`. That and three other choices (private tabs, a dormant `WKWebView` per tab,
  xcconfig vs pbxproj plumbing) are listed as decisions in the doc.
- Five files only show Mozilla pages in their own `WKWebView` and can stay WebKit; four
  import WebKit without using it.

## M3 done (2026-11-06)

**Fennec browses on Gecko** in the iOS 27.2 simulator (iPhone 18 Pro), behind
`GECKO_ENGINE_BUILD=YES`. Eric's design decisions are at the top of `M3-DESIGN.md`.

**Proof** (SimDriver, real Fennec UI, typing into Fennec's own address bar):

| Step | Result | Screenshot |
| ---- | ------ | ---------- |
| Wikipedia article | renders | `m3-fennec-1-site.png` |
| `engine.html` | **GECKO**, `CSS.supports` `true`, UA `rv:162.0 Gecko/162.0 Firefox/162.0`; Fennec's URL bar shows `localhost`, Back lit | `m3-fennec-2-engine.png` |
| follow the link | second page | `m3-fennec-3-followed.png` |
| Back | engine page again, Forward now lit | `m3-fennec-4-back.png` |
| control: stock WebKit Fennec | **NOT GECKO**, `CSS.supports` `false`, AppleWebKit UA | `m3-webkit-2-engine.png` |

Tabs (`TabsProofTest`): opened a second tab and loaded another page; the tray shows both with
their page titles ("Engine check", "Second page"); selecting the first tab shows its GECKO page;
closing the second tab leaves one. Tab thumbnails are blank (screenshots are a stub).

Not shown: **session restore**. After relaunch the tray holds one Homepage tab, but stock WebKit
Fennec does exactly the same under this harness (also with `FIREFOX_ENABLE_SESSION_RESTORE` and
backgrounding the app before terminating), so it's a harness problem I didn't solve, not a
measured Gecko regression. Gecko tabs restore by reloading their saved URL; that path is
untested.

WebKit mode still builds; 179 unit tests (`TabTests`, `TabManagerTests`,
`TabManagerRestoreTabsTests`, `TabManagerPreserveTabsTests`, `BrowserViewControllerTests`,
`TabTrayViewControllerTests`) pass. SwiftLint is clean on every changed file.

**Gecko patch** (local branch `ios-gecko-engine` in `mozilla-firefox`, commit `eb3defcca458`):
`nsAppShell::Run` passes a delegate class set through `GeckoSetAppDelegateClassName` to
`UIApplicationMain` (default `AppShellDelegate`); `GeckoAppShellWillTerminate` and
`GeckoAppShellDidReceiveMemoryWarning` do AppShellDelegate's work for a replacement delegate.
The three functions are added to `libxul.symbols` (without that they link but aren't exported).
Console proof: `GeckoView.Startup` and `nsAppShell::Run`, then Fennec's
`willFinishLaunchingWithOptions`/`didFinishLaunchingWithOptions`.

**How it's built:**
- `gecko-port/FennecGecko/`: xcodegen project for GeckoView (+ `GeckoViewHooks/`),
  `libGeckoEngine.a` (+ `Bridge/`), and the three extensions with `org.mozilla.ios.Fennec.Gecko*`
  IDs; `Gecko.xcconfig`; `build.sh`; entitlements.
- Upstream edits, all inert without the flag: `Fennec.xcconfig` (one include), `Client.xcodeproj`
  (3 lines: a synced `Client/Gecko` folder), `main.swift`, `AppDelegate.swift`, `Tab.swift`,
  `BrowserViewController.swift`, `TabTrayViewController.swift`,
  `BrowserViewController+ToolBarActionMenuDelegate.swift`.
- New in Client: `Gecko/GeckoBridge.swift` (calls libGeckoEngine by symbol name, so Client never
  imports Gecko modules), `Gecko/TabEngine.swift` (a tab's session, view and page state),
  `Gecko/BrowserViewController+GeckoEngine.swift` (the WebKit-free parts of didCommit/didFinish).
- WebEngine: new `Gecko/EngineSessionNewTabDelegate.swift`. GeckoEngine: non-web schemes open
  externally; new-window requests become new Fennec tabs.

**Findings:**
- Gecko's iOS `onNewSession` handler can't work as written: it asserts the returned session is
  open, then calls `open()`, which fatal-errors on an open session.
- Fennec's `navigateInTab` keyed history recording off `webView.url`; it now uses `tab.url` for
  Gecko tabs, otherwise visits would silently never be recorded.
- Fennec's tab tray has an experiment selector besides the segmented control; both needed the
  Private entry disabled.
- The "Class … is implemented in both" console warnings appear in the stock WebKit test run too
  (35 of them); they're from upstream's debug build, not this work.

**Stubbed in Gecko mode** (per the design): all user-script features (logins, autofill, reader
mode, find in page, translations, Summarize, night/no-image mode, context menus), JS dialogs,
downloads, content blocking UI, tab thumbnails, toolbar hide-on-scroll, Clear Data for Gecko's
profile, Gecko session history.

**Reproduce:**
```
cd gecko-port/proof && python3 -m http.server 8765 --bind 127.0.0.1 &
gecko-port/FennecGecko/build.sh            # prints the .app path
xcrun simctl install <udid> <that path>
cd gecko-port/SimDriver && xcodegen generate
TEST_RUNNER_PROOF_BUNDLE=org.mozilla.ios.Fennec \
TEST_RUNNER_PROOF_ARGS="FIREFOX_TEST FIREFOX_CLEAR_PROFILE FIREFOX_SKIP_INTRO FIREFOX_SKIP_WHATS_NEW FIREFOX_SKIP_ETP_COVER_SHEET FIREFOX_SKIP_CONTEXTUAL_HINTS FIREFOX_SKIP_TERMS_OF_USE SKIP_DEFAULT_BROWSER_ONBOARDING SKIP_APPLE_INTELLIGENCE DISABLE_ANIMATIONS" \
TEST_RUNNER_PROOF_SITE_URL='https://en.wikipedia.org/wiki/Gecko_(software)' \
TEST_RUNNER_PROOF_ENGINE_URL='localhost:8765/engine.html' TEST_RUNNER_PROOF_LINK_TAP='0.5,0.4975' \
TEST_RUNNER_PROOF_BACK_ID='TabToolbar.backButton' TEST_RUNNER_PROOF_DIR=<dir> \
xcodebuild test -project SimDriver.xcodeproj -scheme SimDriver \
  -destination 'platform=iOS Simulator,id=<udid>' -only-testing:SimDriverUITests/EngineProofTest
```
`TabsProofTest` takes `TABS_ARGS`, `TABS_RELAUNCH_ARGS`, `TABS_URL_1`, `TABS_URL_2`, `TABS_DIR`.

## M4: on the phone (2026-11-06)

**Result:** Fennec on Gecko runs on Eric's iPhone 17 Pro (iOS 27). Eric loaded his own site,
ai.ericeaglstun.com, and it rendered (`m4-iphone-site.png`). Stock Firefox is still installed
next to it, untouched.

**How Gecko runs without BrowserEngineKit:** single-process. Gecko's iOS port starts its content,
networking and GPU work in BrowserEngineKit process extensions, which need entitlements a dev
certificate can't have. With `MOZ_FORCE_DISABLE_E10S=1` Gecko allows non-e10s (our build isn't
`MOZILLA_OFFICIAL`), but GeckoView's `geckoview.js` hard-coded `remote="true"` on the browser
element, so it still tried to launch a content process (`com.apple.browserEngineKit error 1`).
Gecko patch on `ios-gecko-engine`, `c2950af31193`: only set `remote`/`remoteType`/
`maychangeremoteness` when `browserTabsRemoteAutostart` is true. Proven first in the simulator
with the extensions deleted: engine page GECKO, link, Back. The bridge sets the env var when the
app has no `Extensions` folder, so simulator builds keep multi-process.

**JIT:** `javascript.options.main_process_disable_jit` defaults to true on iOS, and all content
now runs in the main process, so JS is interpreted. Nothing needed switching.

**Device build of Gecko:** `gecko-port/mozconfig-ios-device`, 513 s clean. Xcode 27's iPhone SDK
`.tbd` stubs list only `arm64e, arm64e.x1`; Gecko's lld rejects them ("unknown architecture").
Apple's ld accepts them for arm64, but configure's ld64 probe relied on `LD_PRINT_OPTIONS`, which
ld-prime dropped. Gecko patch `b38ef2b984d9` also accepts "ld: unknown options: --version".

**Signing:** team `EKNXJ2NR3G`, bundle ID `com.rackandpinecone.FennecGecko`. First install used the
team wildcard profile; Fennec then got stuck on the onboarding Skip step, because its prefs,
Nimbus database and tab store live in the app group (`group.<bundle id>`) and a wildcard profile
can't grant one. Needed from Eric: sign Xcode in, accept the updated Program License
Agreement, create the App Group in the portal; the agent linked it to the App ID with his OK.
`device.sh` now signs with that profile (app group, increased memory limit, keychain group).

**Eric's notes:** scrolling stutters a little. Not yet profiled. On UIKit, Gecko's async
scrolling (APZ) stays on without e10s (`gfxPlatform::AsyncPanZoomEnabled`), so the likely costs
are touch handling waiting on a main thread that page layout, interpreted JS and Fennec's UI now
share, and Fennec being a Debug (`-Onone`) build.
It stutters for the whole scroll, on a page with no JavaScript. Likely cause, found in the
source: Gecko on iOS has no hardware vsync. `gfxPlatformMac::CreateGlobalHardwareVsyncSource`
falls back to `GetSoftwareVsyncSource()` with `// TODO: CADisplayLink`, so frames are paced
by a timer that isn't locked to the 120 Hz ProMotion display. Fennec's Info.plist also lacks
`CADisableMinimumFrameDurationOnPhone`, which caps app-driven frame rates at 60 Hz.

**Not yet measured:** speed against WebKit Firefox on real sites, memory use, and whether tabs
restore after a relaunch on the phone. The address bar shows the not-secure icon on an HTTPS
site, because `onHasOnlySecureContentChanged` is still a stub in `TabEngine`.

**Reproduce:**
```
cd mozilla-firefox && MOZCONFIG=../firefox-ios/gecko-port/mozconfig-ios-device ./mach build
firefox-ios/gecko-port/FennecGecko/device.sh     # DEVICE=<udid> to pick a phone
```

### M4: vsync fix for the scroll stutter (2026-11-06)

Gecko patch `101d4c89e53c` on `ios-gecko-engine`: `gfx/thebes/UIKitVsyncSource.mm`, a
`CADisplayLink` on its own run-loop thread, at the screen's maximum frame rate, replacing the
timer-driven software vsync on iOS. `device.sh` adds `CADisableMinimumFrameDurationOnPhone` to
Fennec's Info.plist so the link can run at 120 Hz.

Verified in the simulator, single-process (the phone's mode): Gecko logs the display link at
16.67 ms (the simulator is 60 Hz); the proof run loads Wikipedia and the engine page, follows the
link and goes Back.

On the phone (installed over Wi-Fi, no cable): Eric reports scrolling is "much smoother". The
stutter was the timer-driven vsync.

**Open, found during this check:** the simulator's multi-process mode (with the BrowserEngineKit
extensions) no longer loads pages: the address bar takes the URL but the tab stays on the
homepage. The parent logs `XPC connection received encountered an error` and
`oop-frameloader-crashed`: the WebContent extension process starts, then dies with no crash
report. Ruled out: the vsync patch (fails with `layout.frame_rate=60` and with the commit
reverted), the `geckoview.js` patch (fails with the original file), stale simulator state
(fresh boot and reinstall). Not yet checked: the Fennec-side changes since M3
(`FennecGecko/project.yml` objdir variable, the bridge's `setenv`). Doesn't affect the phone,
which runs single-process. SimDriver's `EngineProofTest` now takes `PROOF_ATTACH` to drive an
app already launched with `simctl launch --console-pty`, which is how Gecko's stderr was read.

### M4: keyboard popping up after scrolling (2026-11-06)

Eric: after scrolling, the keyboard often appeared with nothing focused; keys typed nowhere. Logged
on the phone over Wi-Fi (temporary `fprintf` in `widget/uikit/nsWindow.mm`, plus
`MOZ_LOG=IMEStateManager:5,Focus:4` through `devicectl device process launch
--environment-variables`):

- A tap (often the one that stops a fling) made Gecko call `nsWindow::SetFocus`, which made the
  view first responder. `canBecomeFirstResponder` said yes because `mInputContext` was still its
  default (IME enabled): `SetInputContext` was never called.
- It was never called because focus never reached content: `nsFocusManager` logged `Current
  Window: 0`, `In Active Window: 0`, `SendFocus: 0` when Google's search `textarea` was tapped.
  The view only activated its window on `UIWindowDidBecomeKeyNotification`, which fires at
  launch, before Fennec creates any Gecko view. So no focus events, no IME state, and with the
  first fix alone, no keyboard on text fields.

Gecko patch `f0226134ec44` on `ios-gecko-engine`: `mInputContext` starts disabled; the view
activates its window when it joins a key window (`didMoveToWindow`) and on each touch, deactivates
when it leaves one, and only reacts to key changes of its own window. Eric on the phone: no
keyboard while scrolling, and the keyboard comes up and types into Google's search box.

### M4: lock icon on HTTPS (2026-11-06)

HTTPS pages showed "not secure". GeckoView's iOS `ProgressDelegate` dropped
`GeckoView:SecurityChanged` (a `TODO`), and `TabEngine` stubbed `onHasOnlySecureContentChanged`.

- Gecko patch `4549507d9f53` on `ios-gecko-engine`: `SecurityInformation` and `onSecurityChange` in
  `mobile/ios/GeckoTestBrowser/GeckoView/ProgressDelegate.swift`.
- `GeckoEngineSession` forwards `isSecure` as `onHasOnlySecureContentChanged`. `TabEngine` keeps
  it (false on internal pages) and reports `.hasOnlySecureContent`. `TabWebView.hasOnlySecureContent`
  returns the engine's value for Gecko tabs, so every reader (toolbar, tracking-protection panel,
  middleware) gets it. BVC re-dispatches the lock icon on the event, since its WebKit handler
  compares against `webView.url`, which is always nil for a Gecko tab.

Eric on the phone: lock on HTTPS sites, "not secure" on http://neverssl.com, and the panel says the
connection is secure.

### M4: Release build for the speed comparison (2026-11-12)

`FennecGecko/device.sh` builds optimized by default (`BUILD=release`; `BUILD=debug` is the old
`-Onone` build). It keeps Fennec's developer configuration, so bundle ID, app group and the Gecko
xcconfig hook don't change, and passes on the command line, so SwiftPM packages get it too:
`SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule GCC_OPTIMIZATION_LEVEL=s
ENABLE_NS_ASSERTIONS=NO ENABLE_TESTABILITY=NO`. Output goes to `FennecGecko/build/release/`, so
switching modes doesn't rebuild the other. Gecko's libxul was already `-O3` (`MOZ_OPTIMIZE_FLAGS`
in `obj-ios-device`); only the Swift side was unoptimized.

The `DEBUG` compile condition stays on: clearing `SWIFT_ACTIVE_COMPILATION_CONDITIONS` from the
command line would also clear `SWIFT_PACKAGE` in package targets. It guards only a tab-count leak
check in `Tab.swift` and a theme debug hook.

First clean release build: 254 s. Build log has `-O`, no `-Onone`; `Client` is a single 65 MB
binary instead of the 72 KB stub plus debug dylib of the `-Onone` build. Installed on Eric's
iPhone 17 Pro over Wi-Fi. Not yet judged on the phone.

**M4 closed (2026-11-12).** Eric, on the phone with the optimized build: "It's good enough for
me!" That's the speed verdict against WebKit Firefox. No timings were taken. Memory use and tab
restore after a relaunch on the phone are still unmeasured, and the simulator's multi-process
mode is still broken (see the vsync entry above); none of these block the phone build.

### Trial merge into the fork's main (2026-11-15)

`gecko-engine` (`c172adf64`) merged into `pinecone/main`, which had 37 newer Mozilla commits, on a
throwaway local branch. No conflicts; `Tab.swift`, `BrowserViewController.swift` and
`TabTrayViewController.swift`, changed on both sides, merged automatically. On the merge, for the
iPhone 18 Pro simulator: Fennec on WebKit built in 143 s, SampleBrowser on WebKit in 18 s, Fennec
in Gecko mode (`FennecGecko/build.sh`) in 141 s. Built only, not run. The trial branch was deleted.

### Upstream sync (2026-11-15)

PR #1 on `pinecone-dot-website/firefox-ios` was squash-merged into the fork's `main` (`48af84a40`),
so `gecko-engine`'s commits aren't ancestors of `main`; the content is the same. Branch
`sync/upstream-2026-11-15` starts from that `main` and merges Mozilla's `upstream/main` (27 commits,
356 files, including BrowserKit and MozillaRustComponents package bumps). No conflicts; the
pbxproj merged automatically.

Builds on the iPhone 18 Pro simulator: SampleBrowser on WebKit, 16 s. Both Fennecs first failed:
the Rust components' headers changed under a cached precompiled module ("has been modified since
the module file", then missing `uniffi_merino_*wrexhamclient*` symbols). After deleting
`SwiftExplicitPrecompiledModules` in each DerivedData: Fennec on WebKit 95 s, Fennec in Gecko mode
107 s. Built only, not run.

### Upstream sync (2026-12-03)

Branch `sync/upstream-2026-12-03` starts from `main` (`72dc33afe`) and merges Mozilla's
`upstream/main` at `986cdafdb`: 201 commits, 1,413 files. No conflicts. Eight files were changed on
both sides (`Tab.swift`, `TabWebView.swift`, `BrowserViewController.swift`, `AppDelegate.swift`,
`TabTrayViewController.swift`, `Fennec.xcconfig`, SampleBrowser's `AddressToolbarContainerModel.swift`,
the pbxproj) and all merged automatically. The Gecko include is still the last line of
`Fennec.xcconfig`. Upstream's new `Tab.isSecure` reads `hasOnlySecureContent`, which `TabWebView`
already overrides in Gecko mode, so it gets Gecko's answer. The `WebEngine` protocols didn't change.

Both Fennecs first failed on a missing `ProxyLeakGuardAllFramesAtDocumentStart.js`, a new user script
that webpack generates. After `npm ci && npm run build`, on the iPhone 18 Pro simulator: SampleBrowser
on WebKit 41 s, Fennec on WebKit 94 s, Fennec in Gecko mode 100 s. 
After the merge into `main` (PR #3, merge commit `6dccc0aff`), SimDriver's `EngineProofTest` passed on
the Gecko build (50 s): Wikipedia rendered with the secure shield in the address bar, which confirms
the new `isSecure` reads Gecko's answer; the engine page showed GECKO,
`CSS.supports("-moz-appearance", "none")` true and a `Gecko/162.0 Firefox/162.0` user agent; the
link and Back worked. Screenshots checked, not kept.

## Daily-use gaps (Eric's pick, 2026-12-03)

Long-press menus, JS popups, find in page and downloads, in that order, on branch `gecko/daily-use`.

### Long-press menus (2026-12-03)

**Result:** long-pressing a link or an image in Fennec on Gecko opens Fennec's own long-press menu
(the WebKit build's `createActions`): open in new tab or private tab, bookmark, download, copy,
share, and for images Google Lens, save, copy. Proven in the simulator by SimDriver's
`ContextMenuProofTest` on `gecko-port/proof/longpress.html`: link menu, image menu, then "Open in
New Tab" shows the "New Tab Opened" toast and the tab count goes to 2
(`daily-longpress-link.png`, `daily-longpress-image.png`). Not yet tried on the phone.

How it works:
- Gecko detects the long press itself: touches go through APZ, whose long-tap fires a DOM
  `contextmenu`, and GeckoView's `ContentDelegateChild` sends `GeckoView:ContextMenu`. A
  long-press recognizer in the UIKit widget, tried first, isn't needed and was dropped. (Rechecked
  after the stale-XUL fix below; the first runs were on an old Gecko.)
- Gecko patch `7999ab93d817` on `ios-gecko-engine`: the iOS `ContentDelegate` read the link under
  `linkUri`, but the shared JS sends `uri` (Android reads `uri`), so links always arrived as nil.
- `GeckoEngineSession` turns the event into an `EngineContextMenuElement` and hands it to an
  optional `EngineSessionContextMenuDelegate` (new, in `WebEngine/Gecko/`). Each long press
  used to arrive twice; the cause was in GeckoView and is fixed there (see JS popups).
- `TabEngine` passes it to BVC, which builds the menu with `createActions` and shows it at the
  press through `GeckoContextMenuPresenter`. UIKit only opens context menus from its own gesture,
  so the presenter calls `UIContextMenuInteraction`'s private `_presentMenuAtLocation:` (fine for a
  build that never ships; it falls back to the public edit menu if the selector disappears). A
  clear 1-point preview keeps UIKit from lifting the whole page.

Not done: link previews (the WebKit build clones a `WKWebView`, which would load through WebKit),
context-menu telemetry. An image without a link gets the image menu with the image's URL as the
link, so "Bookmark Link" and "Download Link" act on the image. "Download Link" opens Fennec's
download sheet, but downloads go through WebKit until the downloads step.

Builds: Fennec on WebKit 88 s, SampleBrowserGecko 32 s, Fennec in Gecko mode, all on the iPhone 18
Pro simulator.

### JS popups (2026-12-03)

**Result:** `alert()`, `confirm()` and `prompt()` show as alerts titled with the page origin, like
the WebKit build, and the page gets the answer. SimDriver's `DialogsProofTest` on
`gecko-port/proof/dialogs.html`: alert shown and closed, confirm answered Cancel (page: `confirm
returned false`), prompt showed its default "Gecko", "Eric" typed, OK (page: `prompt returned
"Eric"`) (`daily-dialogs-confirm.png`, `daily-dialogs-prompt.png`). Not yet tried on the phone.

Before: no dialog appeared, and `confirm()` crashed the app.

Gecko patches on `ios-gecko-engine`:
- `40a59cb736b6` UIKit `EventDispatcher`: a JS array holding `null` (a confirm's `btnTitle`) was
  appended to a `CFMutableArray` as NULL, an Objective-C exception that aborts the app. Objects
  already boxed `null` as `kCFNull`; arrays now do too.
- `2c48a552daff` GeckoView iOS: `GeckoSession.init` registers every session handler as a listener,
  and setting a delegate registered it again, so every content, navigation and progress event
  reached its delegate twice (the doubled long-press menus).
- `230292b17726` GeckoView iOS: `PromptDelegate` (new `PromptDelegate.swift`, also added to
  GeckoTestBrowser's project). It answers `GeckoView:Prompt` for alert, button (confirm) and text
  kinds, and passes on `GeckoView:Prompt:Dismiss`. Gecko's prompter waits for every request, so
  without a delegate, and for kinds not handled yet (choice, auth, color, date, file), it answers
  "dismissed" instead of leaving the page waiting.

App side: `EngineSessionPromptDelegate` (new, `WebEngine/Gecko/`); `GeckoEngineSession` maps
GeckoView's prompts to it; `TabEngine` hands them to BVC, and `GeckoPromptPresenter` shows each one
and answers it exactly once (button, Gecko's dismiss, or the tab closing). Gecko's "Prevent this
page from creating additional dialogs" option, offered when dialogs come within 3 s of each other,
shows as an extra red button and does block further dialogs.

Not done: dialogs from background tabs are dismissed (the WebKit build queues them); the title is
the tab's origin, not the calling frame's. HTTP auth and date, color and file pickers use the same prompt channel
and are dismissed for now; untested. (`<select>`: next entry.)

**Found on the way: the simulator app ran a stale Gecko.** `FennecGecko/build/Fennec/.../Client.app`
held a top-level `Frameworks/XUL` from 2026-11-06 11:37 (before the vsync patch), left by some
earlier experiment. `@rpath` finds it before `GeckoView.framework/Frameworks/XUL`, so every
simulator run since then used that Gecko's C++, while GeckoView's Swift was current. The phone
builds don't have the copy, so the M4 results stand. `build.sh` now deletes it. Earlier simulator
results that depended on Gecko C++ changes made after 2026-11-06 11:37 weren't really tested there;
the open "simulator multi-process mode no longer loads pages" note dates from the same day and may
be related.

Builds: Fennec on WebKit 48 s, Fennec in Gecko mode, SampleBrowserGecko 13 s (after `xcodegen
generate`, which picks up the new GeckoView file), GeckoTestBrowser 13 s. Long-press menus rerun on
the corrected build: pass.

### Dropdowns (2026-12-03)

Eric moved `<select>` ahead of find in page: forms use it everywhere, and it rides on the JS-popup
prompt channel.

**Result:** tapping a `<select>` opens a sheet listing its options: optgroups as titled sections,
a checkmark on the chosen option, disabled options greyed and untappable. A single select answers
on the first tap; a multiple select toggles options and answers on Done or when the sheet is swiped
away (like Safari, which applies them as you go). The page sees the new value and a `change`
event. SimDriver's `SelectProofTest` on `gecko-port/proof/select.html`: picked Orange (page:
`fruit=Orange`), then added Wed to the multiple select (page: `days=Mon,Wed`)
(`daily-select-single.png`, `daily-select-multiple.png`). Dialogs and long-press menus rerun: pass.
Not yet tried on the phone.

Gecko patches on `ios-gecko-engine`:
- `c63f69a457b2` GeckoView iOS: `PromptDelegate` carries `choice` prompts (`mode` single or
  multiple; `choices` with ids, labels, disabled, selected, separators, and `items` for optgroups)
  and answers with `{choices: [ids]}`.
- `73b2fcce9aa9` `forms.css`: Android sets `pointer-events: none` on `option`/`optgroup` so a tap in a
  listbox (`multiple` or `size` > 1) lands on the `<select>` and opens the prompt; iOS now matches.
  Without it the tap hit an `<option>` and nothing opened. Packaged, not compiled: `mach build` (not
  `binaries`) and `AddGecko.sh`'s `rsync -L` pick it up.

App side: `EnginePrompt.Kind.choice(multiple:)`, `EnginePromptChoice` and
`EnginePromptResponse.choose` in WebEngine; `GeckoChoicePickerViewController` (a table in a
medium/large sheet), shown by `GeckoPromptPresenter` for choice prompts.

Not done: the picker isn't anchored to the field (Gecko doesn't send its position) and doesn't
follow `Prompt:Update` if the page changes the options while it's open. It uses system colors, not
Fennec's theme.

Builds: Fennec on WebKit 70 s, Fennec in Gecko mode, SampleBrowserGecko, GeckoTestBrowser.

### Find in page (2026-12-03)

**Result:** Find in Page (main menu) opens the system find bar on a Gecko tab, the same
`UIFindInteraction` bar the WebKit build gets from `WKWebView.findInteraction`. Matches are found
case-insensitively, all are highlighted (the current one green, the rest magenta, Gecko's colors),
the bar shows "n of m", and Next/Previous move through them. SimDriver's `FindProofTest` on
`gecko-port/proof/find.html` ("gecko" three times, in three cases): "1 of 3", then Next, "2 of 3"
on the second match (`daily-find-first.png`, `daily-find-next.png`). Long-press menus, dialogs and
dropdowns rerun: pass. Not yet tried on the phone.

Gecko patches on `ios-gecko-engine`:
- `eb1cd8a4629f` GeckoView iOS: `EventDispatcher.query` is now `@MainActor`. It was a plain `async`
  function, so awaiting it from a non-main-actor context dispatched to Gecko from a
  cooperative-pool thread: the first find crashed in `AutoJSAPI::Init`. (`getUserAgent()` had the
  same latent bug; nothing called it.)
- `4d8a9b14cc44` GeckoView iOS: `GeckoSession.findInPage`, `clearFindMatches`, `setFindHighlightAll`,
  over the `GeckoView:FindInPage`/`ClearMatches`/`DisplayMatches` messages that `GeckoViewContent`
  already handles, as Android's `SessionFinder` does.

App side: `EngineSessionFindInPage` (new, `WebEngine/Gecko/`), implemented by
`GeckoEngineSession`. `GeckoFindInPagePresenter` and `GeckoFindSession` (a `UIFindSession`
subclass) in `Client/Gecko/GeckoFindInPage.swift`; the interaction sits on its own first-responder
anchor view, since Gecko's view decides first responder for its keyboard. Upstream edit: three
lines in `BrowserViewController+FindInPage.swift` hand Gecko tabs to `TabEngine.updateFindInPage`.

Two things that looked like bugs and weren't Gecko's:
- The count read "0" at first. The find bar calls `performSearch` on every keystroke; Gecko's match
  counter drops the count of a search a newer one overtakes, leaving `{current: 0, total: 0}` with
  `found: true`. Searching 200 ms after typing stops fixes it.
- Highlight-all only works once a search exists, so it's requested after each find.

Not checked: Cmd-F from a hardware keyboard didn't open the bar in the simulator test (the menu
path did); untested whether the WebKit build behaves the same there. Find runs on iOS 16+ only; the
iOS 15 `FindInPageBar` path still uses WebKit user scripts.

Builds: Fennec on WebKit 52 s, Fennec in Gecko mode, SampleBrowserGecko, GeckoTestBrowser.

### Downloads (2026-12-04)

**Result:** links that download (a non-displayable type, or `<a download>`) save in Fennec on
Gecko. Gecko's own download manager writes the file into `Documents/Downloads`, the folder Fennec's
Downloads panel lists; Fennec shows its usual progress toast, then "✓ <file>" with a Downloads
button. SimDriver's `DownloadsProofTest` on `gecko-port/proof/downloads.html`: a 300 KB binary
(`download.bin`, bytes identical to the server's) and a page saved through `download="saved-page.html"`
both show the completed toast and are listed in the panel with their sizes
(`daily-downloads-toast.png`, `daily-downloads-panel.png`). Long-press menus, dialogs, dropdowns and
find rerun: pass. Not yet tried on the phone.

Before: every download failed silently with `NS_ERROR_FACTORY_NOT_REGISTERED`; the page just stopped
loading.

Why this way: Android's GeckoView swaps in its own external helper app service and hands responses
to the app over JNI. On iOS, Gecko's generic service plus its download manager already save to disk,
keep the page's cookies and session, and handle POST and `blob:` downloads, which re-downloading
from the app wouldn't.

Gecko patches on `ios-gecko-engine`:
- `e831a2b61b90` `docshell/build/components.conf` left `nsExternalHelperAppService`'s
  `external-helper-app-service` contract out on `uikit` as well as Android ("Android has its own"),
  so iOS had none. `DownloadIntegration` now reads `DOWNLOADS_DIRECTORY` on iOS as on Android, and
  `mobile/ios/app/mobile.js` sets `browser.download.useDownloadDir` (Android sets it too), so Gecko
  never tries desktop's XUL "save as" dialog.
- `6bfae2d369e1` UIKit `nsOSHelperAppService::GetMIMEInfoFromOS` was a stub returning nothing, which
  `DoContent` reports as `NS_ERROR_OUT_OF_MEMORY`. It now returns an `nsMIMEInfoUIKit`, using `UTType`
  for the type and extension (`UniformTypeIdentifiers` added to libxul's frameworks).
- `16dd0507cd57` GeckoView iOS: new `GeckoViewDownloads.sys.mjs`, started by `GeckoViewStartup` on
  iOS, watches the download list and sends `GeckoView:DownloadAdded`/`DownloadChanged` (progress at
  most every 250 ms) on the runtime dispatcher, and takes `GeckoView:DownloadCancel`.
  `GeckoRuntime.downloadDelegate` and `cancelDownload(id:)` in Swift.

App side: the bridge sets `DOWNLOADS_DIRECTORY` to `Documents/Downloads` before Gecko starts.
`EngineDownloads`/`EngineDownloadDelegate` (new, `WebEngine/Gecko/`), implemented by `GeckoEngine`.
`GeckoDownloads` (Client/Gecko) wraps each one in an `EngineSavedDownload`, a `Download` subclass
appended to `Download.swift` under `#if GECKO_ENGINE` (the base class's setters are `fileprivate`),
and enqueues it in Fennec's `DownloadQueue`, so the WebKit build's toasts and Cancel apply. Downloads
go to the window that last showed a Gecko tab (one window on a phone).

Gotchas found on the way:
- `EventDispatcher.instance.sendRequest(type, data)` takes two arguments here; the one-object form
  is silently dropped as an invalid event name.
- Not Gecko: SimDriver tests that end with UI still open could leave Fennec running, and the next
  test's `app.launch()` then drove the old instance (the find test typed its URL into the previous
  run's find bar). The proof scripts now `simctl terminate` Fennec first.

Not done or not checked: cancelling (the test downloads finish too fast to cancel); the progress
toast on a slow download; the long-press menu's "Download Link", which still goes through Fennec's
WebKit download path; private-tab downloads are saved to the same folder as normal ones.

Builds: Fennec on WebKit 52 s, Fennec in Gecko mode, SampleBrowserGecko, GeckoTestBrowser.
