# DemoKit

A small toolkit for the two things an app needs around a **demo**: content a newcomer can
explore with some features withheld, and reproducible **App Store screenshots** described as
typed Swift values rather than shell scripts or JSON.

- **Storage-agnostic.** DemoKit holds no entities and knows no database: your catalog produces
  plain values, your app persists them.
- **Typed scenarios.** Locales, shots, routes, orientation, status bar — all Swift, all `Codable`.
- **No fastlane.** A UI test bundle and `xcodebuild` are enough; the host sets the simulator's
  status bar with `simctl` from the same typed values.

## Requirements

| Platform | Minimum |
|---|---|
| iOS | 18 |
| macOS | 15 |
| tvOS | 18 |
| watchOS | 11 |
| visionOS | 2 |

Swift 6.3 / Xcode 27.

## Installation

```swift
dependencies: [
    .package(url: "https://github.com/thomasalbert1993/DemoKit", from: "0.8.0")
]
```

| Product | Link it from | Holds |
|---|---|---|
| `DemoKit` | the app (and the UI test bundle) | content toolkit, `DemoSession`, `DemoLaunch`, `ScreenshotPlan`, `DemoReady` |
| `DemoKitScreenshots` | the UI test bundle only (imports XCTest) | `ScreenshotRunner` |
| `DemoKitOrchestration` | a macOS tool (`swift run`) | `ScreenshotOrchestrator`, `Simulator`, `Shell` |

## Core concepts

| Type | Role |
|---|---|
| `LocalizedText` | A text in several languages, resolved for a locale when the content is built. |
| `DemoClock` | Where "now" comes from: the system, or a fixed instant for reproducible dates. |
| `DemoCatalog` | A content set your app knows how to persist: `makeContent(locale:clock:)`. |
| `DemoSession<Feature>` | The demo state: active for a context, with the features it withholds. |
| `DemoLaunch<Route>` | What a screenshot run asks of the app at launch, carried by launch arguments. |
| `ScreenshotPlan<Route>` / `Shot<Route>` | The locales to run and the shots to take. |
| `StatusBarOverride` / `ScreenshotDeviceTarget` | The simulator's status bar and appearance, for the host. |
| `DemoRoute` / `ScreenshotSession<Route>` | The run from the app's side: the route, and when the capture may be taken. |
| `View.demoScreen(_:)` | A view declares the screen it is; the session raises the marker when it is the route's. |
| `DemoReady` | The accessibility marker the app raises once a route is laid out. |
| `ScreenshotRunner<Route>` | The XCUITest loop: launch, wait, capture, write. |

## Demo content

Author the content as plain values, with `LocalizedText` where the copy is translated:

```swift
struct DemoContent: Sendable {
    var projectName: LocalizedText
    var scenes: [Scene]
    struct Scene: Sendable { var name: LocalizedText; var durationMs: Double }
}

struct ConcertCatalog: DemoCatalog {
    let identifier = "myapp.concert"
    let version = 1

    func makeContent(locale: Locale, clock: DemoClock) -> DemoContent {
        DemoContent(
            projectName: .en("Northern Lights — Live", fr: "Northern Lights — Live"),
            scenes: [
                .init(name: .en("Opening", fr: "Ouverture"), durationMs: 150_000),
                .init(name: "Midnight Sun", durationMs: 225_000),   // a literal reads the same everywhere
            ]
        )
    }
}
```

The app resolves the texts with `resolved(for: locale)` and dates its rows with the clock
(`clock.date(daysAgo: 12)`), then writes them to its own store. `identifier` and `version` are
worth stamping on what was seeded, so a later release can offer a re-seed.

## Demo session and gating

```swift
enum DemoFeature: Hashable, Sendable { case cloudSync, serverConnection, mediaPlayback }

let session = DemoSession<DemoFeature>(restrictedFeatures: [.cloudSync, .serverConnection, .mediaPlayback])
session.onBlocked = { feature in toast.show("Not available in the demo", action: "Sign in") }

// When the demo project opens / closes
session.activate(context: project.id)
session.deactivate()

// Where an action lives (an interactor, a view model)
session.perform(.serverConnection) {
    connect(to: server)              // skipped while the demo is active; onBlocked is told
}

// Or around a control that owns its action
Button("Connect") { … }
    .demoGated(.serverConnection, in: session)
```

The session decides and reports; it shows nothing. An inactive session allows everything,
so code outside the demo context pays nothing.

## Screenshots

### 1. A route shared by the app and the UI test bundle

Any `Codable` type. Keep it semantic (a cue *number*, not an id), so the plan survives a re-seed.

```swift
enum ScreenshotRoute: Codable, Hashable, Sendable {
    case projectsList
    case home(cue: String)
    case editor(cue: String)
}
```

### 2. The plan, in the UI test bundle

```swift
import DemoKit

enum AppScreenshots {
    static let plan = ScreenshotPlan(locales: [.enUS, .frFR], shots: [
        Shot("home",           route: .home(cue: "3")),
        Shot("home-landscape", route: .home(cue: "3"), orientation: .landscape, devices: .pad),
        Shot("editor",         route: .editor(cue: "5")),
        Shot("projects",       route: .projectsList),
    ], fixedTime: ISO8601DateFormatter().date(from: "2026-12-04T09:41:00Z"))
}
```

A shot may play **gestures** once its route is on screen — what a user does to reach the state
the screenshot shows. Controls are an enum of the app's conforming to `DemoControl` (a `key`, the
accessibility identifier, so cases may carry a parameter), declared on the route as
`typealias Control = AppControl`; the steps then infer it:

```swift
enum AppControl: DemoControl {
    case networkState, networkPopover
    case serverRow(id: String)
    var key: String {
        switch self {
            case .networkState: "home.toolbar.networkState"
            case .networkPopover: "home.networkStatus"
            case .serverRow(let id): "home.networkStatus.server.\(id)"
        }
    }
}

Shot("network-status", route: .home(cue: "3"), steps: [
    .tap(.networkState),
    .waitFor(.networkPopover),
    .tap(.serverRow(id: "4")),
])

// In the app
Button { … }.demoControl(AppControl.networkState)
PopoverContent().demoContainer(AppControl.networkPopover)
```

`tap`, `longPress`, `swipe`, `type(_:into:)`, `waitFor`, `wait`: every step waits for its element up
to the shot's `stepTimeout` and fails the shot with the missing identifier otherwise.

A catalog may also describe the **environment** the demo plays in — the world around the
content that no store holds (connectivity, a connected device, a signed-in account…): a `Codable`
type of the app's, declared on the route (`typealias Environment = Connectivity` in `DemoRoute`)
and built by the catalog's `makeEnvironment()`. A plan or a shot may set another one as a value,
`environment: .offline`, that travels whole to the app; the app's interactors show the
environment's values in place of the live ones so every screen tells the same story.

A plan may name the catalog to seed, when the screenshots want fuller content than the demo a
newcomer explores: `ScreenshotPlan(…, catalog: ShowcaseCatalog())` or `catalogIdentifier:
"myapp.showcase"`. Only the identifier reaches the app, which resolves it to its catalog
(`session.catalog`); `nil` means the app's own demo content.

### 3. The test

```swift
import XCTest
import DemoKit
import DemoKitScreenshots

final class ScreenshotTests: XCTestCase {
    @MainActor
    func testScreenshots() throws {
        continueAfterFailure = true
        try ScreenshotRunner(plan: AppScreenshots.plan).run(in: self)
    }
}
```

For every locale and shot the runner launches the app with the shot's `DemoLaunch`, waits for
the `DemoReady` marker, lets the layout settle, captures `XCUIScreen.main`, writes
`<SCREENSHOTS_DIR>/<locale>/<device>-<NN>-<shot>.png` and attaches the PNG to the test.

### 4. The app

The route maps to the screen the capture ends on (`DemoRoute`), and a `ScreenshotSession`
decides when the marker goes up: once the app said its content is in place **and** the route's
screen appeared. Any other screen's appearance is ignored, so a Home a route passes through on
its way to a modal never reports in the modal's place.

```swift
extension ScreenshotRoute: DemoRoute {
    enum Screen: Hashable, Sendable { case projectsList, home, editor }
    var screen: Screen { … }
}

// As early as possible (before the UI): is this a screenshot run?
switch DemoLaunch<ScreenshotRoute>.detect() {
    case .launch(let launch):
        let session = ScreenshotSession(launch: launch)      // ephemeral store, blocked network…
        seedDemo(clock: session.clock, locale: session.locale)
        session.contentDidLoad()
    case .unreadable(let reason): log(reason)                 // a normal launch, and why
    case .none: break
}

// In the views: declare the screen, nothing else
HomeView()
    .demoScreen(ScreenshotRoute.Screen.home, extraDelay: 0.7)   // the breakdown scrolls after it appears
```

`detect()` never reports a run inside a unit-test host, so a scheme carrying the argument can't
turn the tests into one. Under the hood `DemoReady.markReady` raises a one-point transparent
window above everything: a marker that XCUITest finds even when the app's content lives under
sheets and covers. In a hierarchy without modals, `View.demoReadyMarker(isReady)` does the same.

The launch arguments also carry `-AppleLanguages (fr) -AppleLocale fr_FR`, so the process runs
in the shot's locale with no code in the app.

### 5. The host

The status bar is the simulator's: the host sets it before each run, from the same typed values.
`DemoKitOrchestration` does the whole loop from a small macOS tool — build once, then per device
boot, appearance, status bar, `xcodebuild test-without-building`, and a table of the PNG sizes:

```swift
// Tools/Screenshots/Sources/screenshots/main.swift
let configuration = ScreenshotOrchestrator.Configuration(
    project: repository.appendingPathComponent("MyApp.xcodeproj"),
    scheme: "MyApp - Screenshots",
    testBundle: "MyAppScreenshots",
    devices: [
        .init(simulatorName: "iPhone 17 Pro Max", runtime: "iOS 27.2"),
        .init(simulatorName: "iPad Pro 13-inch (M5)", runtime: "iOS 27.2", statusBar: .init(time: "21:30", batteryLevel: 80)),
    ],
    output: repository.appendingPathComponent("fastlane/screenshots")
)
try ScreenshotOrchestrator(configuration: OrchestratorOptions.apply(CommandLine.arguments.dropFirst(), to: configuration)).run()
```

`OrchestratorOptions` reads `--devices`, `--runtime`, `--time`, `--battery`, `--appearance`, `--output`,
`--skip-build` and `--help` over the configuration.

In the app, `DemoRun.throwawayDefaults(suiteName:)` gives a run an empty `UserDefaults` suite and
`DemoRun.disableAnimations()` turns UIKit's animations off.

| Runner environment | Meaning |
|---|---|
| `SCREENSHOTS_DIR` | Where the `<locale>/` folders go; attachments only when unset. |
| `SCREENSHOTS_APPEARANCE` | `light` or `dark`: only the shots of that appearance are taken. |

A simulator process writes to the host's file system directly; when it can't, every capture is
still in the result bundle (`xcrun xcresulttool export attachments`).

## Testing

```sh
swift test
```

## License

MIT — see [LICENSE](LICENSE).
