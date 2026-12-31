# Clasp

Clasp is an iPhone app that locks distracting apps until you tap a Clasp NFC card, either when you choose or on a schedule. After a session you can post it to a feed for friends. The design is minimalist: obsidian in Dark Mode and chalk in Light Mode, set in Poppins, with category colors as the only accents. The Xcode project, app target and app folder are all named `Clasp`.

`AGENTS.md` carries the same context for other coding agents. When you change how the app is built or how a lock stays honest, update both files.

## Project layout

`Clasp.xcodeproj` has three targets: `Clasp` (the app) and two extensions embedded in it, `ClaspShield` (shield configuration) and `ClaspSchedule` (DeviceActivity monitor). Folders sync with the project, so a new file under `Clasp/`, `ClaspShield/`, `ClaspSchedule/` or `Shared/` joins its targets without editing the project. `Shared/` belongs to both `Clasp` and `ClaspSchedule`.

- `Clasp/App/`: `ClaspApp` (`@main`, the SwiftData schema, the debug demo), `RootView` (onboarding or tabs, the post sheet, the error alert), `MainTabView` (Home, Schedules, Feed, Groups, Stats), `AppConfig` (URLs and limits). Settings opens as a sheet from the gear on Home.
- `Clasp/DesignSystem/`: tokens (`Spacing`, `Radius`, `Color.textPrimary`…, whose values are the Theme color sets in the asset catalog), `AppTextStyle` with `.appText(_:)` (Poppins Medium, the only weight bundled), button styles, `ScreenStyle` (`.claspTitle`, `.claspPage`, `.claspForm`, `.claspSheet`), `Panel`, `SectionHeader`, `Rule`, `Avatar`, `ClaspCard`, brand marks (`ClaspGlyph`, `ClaspWordmark`; the editable SVGs are in `Brand/` and copied into the asset catalog), category tiles and colors, `PostPhoto`.
- `Clasp/Features/<Feature>/`: Home, Schedules, Feed (posts, leaderboard), Friends (the Groups tab, to the right of Feed: your group, groups, solo sessions, challenges, friends and their profiles), Stats, Session (the sheet to describe and post a session), Settings, Onboarding.
- `Clasp/Models/`: SwiftData models (`FocusSession`, `FocusSchedule`, `PairedCard`, `BlockMode`, `FocusChallenge`), `SessionCategory`, and `Preferences.swift` (`AppStorageKey`, `AppDefaults`).
- `Clasp/Services/`: `ClaspController` (lock in, unlock, pairing, schedules; the one place that decides shields), `ScreenTimeService` (applies them), `ScheduleMonitoring` (hands schedules to DeviceActivity), `CardReader` (Core NFC), `ClaspCardLink`, `FocusStats`, `ReminderService`, `SocialService`.
- `Clasp/Utilities/`: `DurationFormat`, `Weekdays`, `PhotoProcessing`, haptics.
- `Clasp/PreviewSupport/PreviewData.swift`: sample data for previews and the demo.
- `Shared/`: what the app and `ClaspSchedule` both use: `ScheduleWindow`, `ScheduleRule` (with `ScheduleStorage` and `ScheduleActivity`), `Shields`, `AppGroup`.
- `ClaspShield/`: the screen iOS shows when someone opens a locked app.
- `ClaspSchedule/`: `ScheduleMonitor`, which locks and unlocks schedules while Clasp is closed.

## How Clasp works

- Screen Time: `AuthorizationCenter` with `.individual`. Sessions from Home use the `ManagedSettingsStore` named `.clasp`; each schedule has its own, `.schedule(id)`. iOS combines the shields of every store. `ClaspController.refresh()` re-applies shields each time the app comes to the foreground.
- Schedules: `ScheduleMonitoring` saves the enabled schedules to the App Group and asks DeviceActivity for daily intervals. An overnight schedule becomes two, split at midnight. `ScheduleMonitor` checks the schedule's real times before it locks or unlocks, and logs each start and end in the App Group. The app turns that log into sessions, then makes shields and sessions match the clock, which covers missed callbacks and the simulator, where DeviceActivity never fires.
- App Group: the `APP_GROUP_IDENTIFIER` build setting feeds the entitlements and the `ClaspAppGroup` Info.plist key, which `AppGroup` reads.
- Cards carry an NDEF URI record `clasp://card/<ID>`. IDs are 6 to 64 characters of A–Z, 0–9 and "-". To accept `https://<host>/card/<ID>` too, add the host to `AppConfig.cardHosts`.
- Debug builds accept any NDEF tag as a card (ID `DEV-` plus a hash). Without NFC, as in the simulator, they use `SimulatedCardReader`, which always reads `SIMULATED-CARD`. Settings has Practice (“Try without a card”), compiled out of release builds: scans, groups and lock-ins work before a card exists. Apps are shielded only when Screen Time is allowed and the mode has apps. It can't be turned off while locked in.
- Keep a lock honest. While locked in, the last card can't be removed, the active mode can't be edited or deleted, Erase is off and strict mode can't be turned off. A schedule that's locking can't be edited, turned off or deleted. Unlocking early needs the card, and the schedule then stays unlocked until its next run. Strict mode stops apps being deleted. Emergency unlocks are limited per month (`AppConfig`).
- When a session ends, `ClaspController.sessionToReview` opens the post sheet: a title, details, a category and a photo, which feed Stats and the Feed.
- Groups: its own tab, immediately to the right of Feed. The hub lists, in order: Your group, Groups, Solo sessions, Challenges and Friends. New group saves a group of friends on this iPhone. Lock in from a group uses `LockInContext(groupID:groupName:)`, the same card scan as Home, and the group stays up until you unlock. Joining a live group sets the session's title, category, `groupID` and `joinedFriendName`. A group you're locking in with can't be deleted. A challenge counts your own locked time since it was created.
- Errors: `ClaspController.presentedError` shows over the screen on top. Give every sheet `.claspSheet()` (or `.claspErrorAlert()`), or an error raised behind it closes it.
- Never end a session on launch because authorization looks off: the status loads late.
- Wording: people "lock in" and "unlock", and get "emergency unlocks". Code keeps older names such as `clasp(with:)`, `release()` and `isClasped`.

## Build settings

- iPhone only (`TARGETED_DEVICE_FAMILY = 1`, portrait), because Screen Time shielding and NFC reading need an iPhone. Deployment target iOS 27.0, built with Xcode 27.1.
- The app target has `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so types are main-actor isolated by default. Mark code `nonisolated` or `@concurrent` only when it really needs to run off the main actor. The extension targets keep the nonisolated default, so code in `Shared/` is marked `nonisolated`.
- `SWIFT_VERSION` is 5.0. Don't change it to 6 unless the user asks.
- `MemberImportVisibility` is on: a file must import every module whose members it uses (UIKit for `UIColor`, FamilyControls, SwiftData, StoreKit), even when another import brings it in.
- Entitlements: `Clasp/Clasp.entitlements` (Family Controls, NFC tag reading, App Groups), `ClaspShield/ClaspShield.entitlements` (Family Controls) and `ClaspSchedule/ClaspSchedule.entitlements` (Family Controls, App Groups).
- Bundle IDs are placeholders (`devplaceholder.NP1UQ0C5.Clasp`, with `.ClaspShield` and `.ClaspSchedule` after it for the extensions), and the App Group is `group.` plus the app's. The extensions' IDs must start with the app's, so change them together.

## Building from the command line

`xcode-select` points to CommandLineTools on this Mac. Put `DEVELOPER_DIR` in front of every `xcodebuild` and `xcrun` call:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

# iOS build (no signing). Add -configuration Release for a release build.
xcodebuild -project Clasp.xcodeproj -scheme Clasp \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

- Run `xcrun simctl list runtimes` to see which iOS simulators are installed before trying a simulator destination.
- The editor's SourceKit uses the CommandLineTools toolchain, so it reports errors that aren't real ("Cannot find … in scope", "No such module 'UIKit'", macro plugin not found). Trust `xcodebuild`.
- Command-line builds don't add new strings to the String Catalogs. Building in Xcode does, or run `xcrun xcstringstool sync <catalog> --stringsdata <files>` with the `.stringsdata` files from the build.
- Debug builds open on sample data with launch arguments, for trying Clasp in the simulator and taking screenshots. Nothing is saved, and Screen Time counts as allowed. `-ClaspDemo` takes `ready`, `locked`, `scheduled`, `review` or `friends` (opens the Groups tab); `-ClaspTab` takes `home`, `schedules`, `feed`, `groups` or `stats`; `-hasCompletedOnboarding YES` skips onboarding. For example: `xcrun simctl launch booted devplaceholder.NP1UQ0C5.Clasp -ClaspDemo ready -ClaspTab feed -hasCompletedOnboarding YES`.

## Conventions

- Use SwiftUI only. Use UIKit only through `UIViewRepresentable`, and only when SwiftUI can't do the job.
- Manage state with the Observation framework (`@Observable`, `@State`, `@Bindable`, `@Environment`), not `ObservableObject` or `@Published`.
- Use SwiftData for persistence unless there's a reason not to. New properties on existing models are optional or have defaults, so stores from earlier versions migrate.
- Use async/await and structured concurrency, not completion handlers or Combine.
- Keep the look minimalist. Use the DesignSystem tokens and `.appText(_:)` rather than raw fonts, sizes or colors (charts set Poppins sizes with `ClaspFont`). Screens use `.claspTitle` and `.claspPage`, forms `.claspForm` with `.listRowBackground(Color.surfaceRaised)`. Use Liquid Glass only on navigation-layer controls.
- Read and write preferences with `@AppStorage(AppStorageKey.…)` and defaults from `AppDefaults`. Add new keys to `AppStorageKey.all` so Erase clears them.
- Show durations with `DurationFormat.short` and give VoiceOver `DurationFormat.spoken`.
- Every view gets a `#Preview` that uses `.previewEnvironment()` (sample data and a simulated card). Use `#Playground` for quick experiments.
- Follow the Human Interface Guidelines: use SF Symbols, support Dynamic Type, Dark Mode and VoiceOver.
- Put user-facing strings in a String Catalog (`Localizable.xcstrings`; the extension has its own). Write whole sentences rather than joining translated pieces.
- Write tests with Swift Testing (`import Testing`, `@Test`, `#expect`), not XCTest.

## Placeholders

- `AppConfig` URLs point to example.com.
- `SampleSocialService` returns sample friends, groups, posts, challenge invitations and shared stats until Clasp has accounts. Kudos, groups and challenges work only on this iPhone for now. Groups you create are saved on the iPhone.

## Skills

The `apple-skills` plugin is installed at user scope from the `indie-apple-stack` marketplace. Its category skills cover iOS, SwiftUI, Swift, design, testing, App Store and more (for example `/apple-skills:ios`, `/apple-skills:generators`). Use them for code review, HIG checks, feature generation and App Store prep. Update it with `/plugin marketplace update indie-apple-stack`.

## Before finishing a change

1. Build for iOS with the command above, and make sure it succeeds with no new warnings.
2. If the change touches previews, `PreviewData` or `#if DEBUG` code, build Release as well.
3. Run the tests if there are any.
