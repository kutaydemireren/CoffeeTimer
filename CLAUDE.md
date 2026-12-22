# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Maintainer and product docs are kept outside this repo; if a `CLAUDE.local.md` exists next to this file, read it first.

## Project

CoffeeTimer is a free, open-source iOS brewing timer (SwiftUI, iOS 26+, Swift 5) that walks the user through a brew step by step. It ships built-in brew methods (V60, Chemex, AeroPress, French Press, ...), custom recipes and methods, and a coffee/water ratio calculator. It is published on the App Store. Default branch is `main`; `develop` also exists.

Dependencies come from Swift Package Manager through the Xcode project (no Package.swift): `firebase-ios-sdk` (Analytics without IDFA, Crashlytics) and `lottie-ios`.

## Build and test

There is one Xcode project (`CoffeeTimer.xcodeproj`), one shared scheme (`CoffeeTimer`) and two targets: the app and `CoffeeTimerTests` (XCTest, `@testable import CoffeeTimer`). No linter or Makefile is configured. GitHub Actions runs the unit tests on every pull request and push to `main` by calling the fastlane `checks` lane.

The build needs `CoffeeTimer/iOS/Resources/GoogleService-Info.plist`. It is gitignored, so a fresh clone or worktree fails with "Build input file cannot be found" until you copy it in from an existing checkout, or copy `.github/ci/GoogleService-Info-placeholder.plist` there for builds and tests that need no real Firebase project (`fastlane checks` does that when the file is missing). Never commit it.

```sh
# Run all tests the way CI does (needs `bundle install` once)
bundle exec fastlane checks                             # on the Mac, as a Mac Catalyst app
bundle exec fastlane checks simulator:"iPhone 17"       # on an iOS simulator

# Run all tests with xcodebuild
xcodebuild test -project CoffeeTimer.xcodeproj -scheme CoffeeTimer \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# Run one test class or one test method
xcodebuild test -project CoffeeTimer.xcodeproj -scheme CoffeeTimer \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:CoffeeTimerTests/RecipeRepositoryImpTests/test_getSelectedRecipe_whenNotExists_shouldReturnNil
# (drop the method name to run the whole class)
```

CI runs the tests as a Mac Catalyst app because a booted simulator overloads the hosted runners until GitHub loses them (actions/runner-images#15553). For that, the app target sets `SUPPORTS_MACCATALYST = YES` in the Debug configuration only. Release keeps `NO`, so the shipped app is iOS only. Code and tests therefore have to compile for Mac Catalyst too. For behavior that differs between iOS and Catalyst, also run the tests on a simulator.

## Checks and releases

fastlane is the entry point for both, on CI and locally. The lanes are in `fastlane/Fastfile`; `bundle exec fastlane lanes` lists them.

- Use a built-in fastlane action for a step if there is one. Otherwise write a custom action in `fastlane/actions/<name>.rb` with a description and options. Don't put long scripts in lanes.
- Keep the files in `.github/workflows` thin. They hold triggers, permissions, secrets mapped to environment variables, concurrency, time limits, checkout, Ruby, caches and the upload of logs after a failure. Each job then runs one lane.
- Pin third-party actions to a full commit SHA, and pass workflow inputs to commands only through environment variables.
- `.xcode-version` pins the Xcode version CI uses.

## Architecture

Layered, protocol-first design. Each layer depends on protocols from the layer below.

- **Domain** (`CoffeeTimer/Entities`, `BrewMethod`, `Recipe`, `RecipeInstructions`, `Timer`): entities plus use cases (`GetBrewMethodsUseCase`, `CreateRecipeFromContextUseCase`, ...) and the repository protocols they call.
- **Data** (`CoffeeTimer/Repository`, `Network`): `*RepositoryImp` implementations, DTOs and mappers (`Repository/Shared/DTOs.swift`, `RecipeMapper`), `Request` types and `NetworkManagerImp`. Local persistence is `StorageImp`, which JSON-encodes `Codable` values into `UserDefaults` (keys such as `selectedRecipe` and `savedRecipes`).
- **Presentation** (`CoffeeTimer/iOS`): SwiftUI views with `ObservableObject` view models under `Scene/<Feature>`. Navigation is done by flow views in `Scene/Flow` (`AppFlowView` is the root). Child view models expose Combine publishers (`didComplete`, `didRequestEdit`) and the parent flow view model subscribes to them to present or dismiss screens.
- **Analytics** (`CoffeeTimer/Analytics`): `AnalyticsTracker` protocol with a Firebase-backed implementation. View models track `AnalyticsEvent`s, and tests in `CoffeeTimerTests/Source/Analytics` assert the events each view model sends.

Brew methods and their step-by-step instructions are remote JSON, not bundled code:
- `data/v0/brew-methods.json` and `data/v0/brew-instructions/<method-id>.json` are the source.
- DEBUG builds fetch them from `raw.githubusercontent.com/.../main/data/v0/...`, so they read whatever is on `main` on GitHub. Release builds fetch from Firebase Hosting (`data/public/v0/...`). See `GetBrewMethodsRequest` and `FetchRecipeInstructionsRequest`.
- `data/public/` is the Firebase Hosting site (coffeetimer.app). Besides the JSON it holds the privacy policy and support pages, including pages for the separate CookingTimer app.

`ReviewPromptPolicy` (`CoffeeTimer/ReviewPrompt`) decides when the app may ask for an App Store review. The system prompt itself is requested in `iOS/ViewModifiers/View+ReviewPrompt.swift`.

The custom method editor lives in `BrewMethod/Editor` (draft model and compiler) and `Scene/MethodEditor` (views). It works in grams for a reference dose and saves the same `put` / `message` / `pause` instruction steps the brew engine already runs.

App startup (`CoffeeTimerApp` → `AppDelegate`) runs `AppInitializerImp` first. It applies `Migration`s through `MigrationRunnerImp`, which stores completed migration versions in `UserDefaults`, and only then configures Firebase. To change the persisted recipe format, add a new `Migration` with a higher `version` and register it in `AppInitializer.swift`.

## Conventions

- Every dependency is a protocol (`Foo`) with a concrete `FooImp`. Implementations take their dependencies as init parameters with production defaults (`init(repository: BrewMethodRepository = BrewMethodRepositoryImp())`), and tests inject mocks through those parameters.
- Tests mirror the source layout: `CoffeeTimerTests/Source/...` holds `<Type>ImpTests`, `CoffeeTimerTests/Mock/...` holds hand-written `Mock<Protocol>` classes, and `CoffeeTimerTests/Resources/*.json` holds instruction fixtures loaded through `Utils/loadInstructions.swift`. Test methods are named `test_<method>_when<Condition>_should<Result>`.
- Preview and stub data lives in `CoffeeTimer/Preview Content` (`Entities+Stub.swift`, `Instructions+Stub.swift`).
- Colors come from named assets in `iOS/Resources/Colors.xcassets` (`backgroundPrimary`, `foregroundPrimary`, ...). The app forces the light color scheme.

## Guardrails

- This is a public open-source repository. Never commit anything private: keys, `GoogleService-Info.plist`, personal data or internal notes.
- Repo docs hold only what someone who clones the repo needs to build, run, test or contribute to the code. Product, distribution, marketing, growth and maintainer-local notes never go in the repo, because it is public.
- Releases go through the Release workflow, which the maintainer runs; the runbook is kept outside this repo. Agents may edit the pipeline files (`.github/workflows`, `fastlane`, `Gemfile`, `Gemfile.lock`, `.xcode-version`), but never run the release workflow or the `release` and `tag` lanes, never call App Store Connect or TestFlight, and never handle signing assets or secrets.
- `fastlane/metadata/en-US/release_notes.txt` holds only the user-facing What's New text for the next version: what the version introduces, written for App Store readers. Nothing about how the release is run, no checklists, internal notes or conversation context.
- Never run `firebase deploy` (from `data/`): it publishes the live brew data and website.
- Edits to `data/v0` take effect for every DEBUG build once they reach `main` on GitHub. Keep the JSON schema backward compatible with the shipped app.

More agent rules: [.claude/rules/](.claude/rules/).
