# Clasp

Clasp is an iPhone app that shields distracting apps until you tap a Clasp NFC card. The design is minimalist and monochrome. The Xcode project and app target are still named `MyApp`; the name people see is Clasp.

## Project layout

`MyApp.xcodeproj` has two targets: `MyApp` (the app) and `ClaspShield` (a shield configuration extension embedded in the app). Folders sync with the project, so a new file under `MyApp/` or `ClaspShield/` joins its target without editing the project.

- `MyApp/App/`: `ClaspApp` (`@main`), `RootView` (onboarding or tabs), `MainTabView` (Home, Social, Stats, Settings), `AppConfig` (URLs and limits).
- `MyApp/DesignSystem/`: tokens (`Spacing`, `Radius`, `Color.textPrimary`…), `AppTextStyle` with `.appText(_:)`, button styles, `ClaspRing`, brand marks, panels.
- `MyApp/Features/<Feature>/`: Home, Onboarding, Social, Stats, Settings.
- `MyApp/Models/`: SwiftData models (`FocusSession`, `PairedCard`, `BlockMode`) and `Preferences.swift` (`AppStorageKey`, `AppDefaults`).
- `MyApp/Services/`: `ClaspController` (clasp, release, pairing; the one place that changes shields), `ScreenTimeService`, `CardReader` (Core NFC), `ClaspCardLink`, `FocusStats`, `ReminderService`, `SocialService`.
- `MyApp/Utilities/`: `DurationFormat`, haptics.
- `MyApp/PreviewSupport/PreviewData.swift`: sample data for previews.
- `ClaspShield/`: the screen iOS shows when someone opens a shielded app.

## How Clasp works

- Screen Time: `AuthorizationCenter` with `.individual`, and a `ManagedSettingsStore` named `.clasp`. `ClaspController.refresh()` re-applies shields each time the app comes to the foreground.
- Cards carry an NDEF URI record `clasp://card/<ID>`. IDs are 6 to 64 characters of A–Z, 0–9 and "-". To accept `https://<host>/card/<ID>` too, add the host to `AppConfig.cardHosts`.
- Debug builds accept any NDEF tag as a card (ID `DEV-` plus a hash). Without NFC, as in the simulator, they use `SimulatedCardReader`, which always reads `SIMULATED-CARD`.
- Keep a clasp honest. While clasped, the last card can't be removed, the active mode can't be edited or deleted, Erase is off and strict mode can't be turned off. Strict mode stops apps being deleted. Emergency releases are limited per month (`AppConfig`).
- Never end a session on launch because authorization looks off: the status loads late.

## Build settings

- iPhone only (`TARGETED_DEVICE_FAMILY = 1`, portrait), because Screen Time shielding and NFC reading need an iPhone. Deployment target iOS 27.0, built with Xcode 27.1.
- The app target has `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so types are main-actor isolated by default. Mark code `nonisolated` or `@concurrent` only when it really needs to run off the main actor. The extension target keeps the nonisolated default.
- `SWIFT_VERSION` is 5.0. Don't change it to 6 unless the user asks.
- `MemberImportVisibility` is on: a file must import every module whose members it uses (UIKit for `UIColor`, FamilyControls, SwiftData, StoreKit), even when another import brings it in.
- Entitlements: `MyApp/Clasp.entitlements` (Family Controls, NFC tag reading) and `ClaspShield/ClaspShield.entitlements` (Family Controls).
- Bundle IDs are placeholders (`devplaceholder.NP1UQ0C5.MyApp`, and `.ClaspShield` after it for the extension). The extension's must start with the app's, so change them together.

## Building from the command line

`xcode-select` points to CommandLineTools on this Mac. Put `DEVELOPER_DIR` in front of every `xcodebuild` and `xcrun` call:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

# iOS build (no signing). Add -configuration Release for a release build.
xcodebuild -project MyApp.xcodeproj -scheme MyApp \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

- No iOS simulator runtimes are installed yet. Run `xcrun simctl list runtimes` to check before trying a simulator destination.
- The editor's SourceKit uses the CommandLineTools toolchain, so it reports errors that aren't real ("Cannot find … in scope", "No such module 'UIKit'", macro plugin not found). Trust `xcodebuild`.
- Command-line builds don't add new strings to the String Catalogs. Building in Xcode does, or run `xcrun xcstringstool sync <catalog> --stringsdata <files>` with the `.stringsdata` files from the build.

## Conventions

- Use SwiftUI only. Use UIKit only through `UIViewRepresentable`, and only when SwiftUI can't do the job.
- Manage state with the Observation framework (`@Observable`, `@State`, `@Bindable`, `@Environment`), not `ObservableObject` or `@Published`.
- Use SwiftData for persistence unless there's a reason not to.
- Use async/await and structured concurrency, not completion handlers or Combine.
- Keep the look minimalist. Use the DesignSystem tokens and `.appText(_:)` rather than raw fonts, sizes or colors. Use Liquid Glass only on navigation-layer controls.
- Read and write preferences with `@AppStorage(AppStorageKey.…)` and defaults from `AppDefaults`. Add new keys to `AppStorageKey.all` so Erase clears them.
- Show durations with `DurationFormat.short` and give VoiceOver `DurationFormat.spoken`.
- Every view gets a `#Preview` that uses `.previewEnvironment()` (sample data and a simulated card). Use `#Playground` for quick experiments.
- Follow the Human Interface Guidelines: use system fonts and SF Symbols, support Dynamic Type, Dark Mode and VoiceOver.
- Put user-facing strings in a String Catalog (`Localizable.xcstrings`; the extension has its own). Write whole sentences rather than joining translated pieces.
- Write tests with Swift Testing (`import Testing`, `@Test`, `#expect`), not XCTest.

## Placeholders

- `AppConfig` URLs point to example.com.
- `SampleSocialService` returns sample friends until Clasp has accounts.

## Skills

The `apple-skills` plugin is installed at user scope from the `indie-apple-stack` marketplace. Its category skills cover iOS, SwiftUI, Swift, design, testing, App Store and more (for example `/apple-skills:ios`, `/apple-skills:generators`). Use them for code review, HIG checks, feature generation and App Store prep. Update it with `/plugin marketplace update indie-apple-stack`.

## Before finishing a change

1. Build for iOS with the command above, and make sure it succeeds with no new warnings.
2. If the change touches previews, `PreviewData` or `#if DEBUG` code, build Release as well.
3. Run the tests if there are any.
