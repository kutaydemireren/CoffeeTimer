# Releasing CoffeeTimer

A release is one manual run of the **Release** workflow (`.github/workflows/release.yml`). You type a version, and the workflow builds the app, uploads it to App Store Connect, submits it for review and tags the commit. Pull requests and pushes to `main` run the **Checks** workflow (`.github/workflows/checks.yml`), which builds the app and runs the unit tests.

## What the release workflow does

1. **Check inputs.** It stops unless the run is on `main`, the version looks like `1.2.0`, and `docs/release-notes/<version>.md` exists.
2. **Unit tests.** It runs the Checks workflow. Nothing is built for release if a test fails.
3. **Build, upload and submit** (job `release`, in the `release` environment, on a `macos-26` runner with Xcode 26.6). The steps are in `fastlane/Fastfile`, lane `release`:
   1. Reads the What's New text: the first fenced block under `## What's New` in `docs/release-notes/<version>.md`. The run fails if the file, the heading or the block is missing, or if the text is longer than 4000 characters.
   2. Stops if App Store Connect already has a review submission for the app that is waiting, in review, rejected, or created but not sent. The submit step would fail on it later, after a long build and upload (see "If a run fails").
   3. Asks App Store Connect for the highest build number uploaded for this version and adds 1. The first build of a new version is 1.
   4. Archives a Release build with `MARKETING_VERSION=<version>` and `CURRENT_PROJECT_VERSION=<build>`. These are set at build time only; nothing is committed back to `main`.
   5. Exports an App Store `.ipa`. Xcode signs it with a cloud-managed Apple Distribution certificate, using the App Store Connect API key (see "How signing works").
   6. Uploads the build and waits until App Store Connect has processed it. The build is not sent to TestFlight testers.
   7. Creates the App Store version if it does not exist yet, sets What's New for every language of the app, and submits the version for review. It uploads no screenshots and no other metadata.
   8. Deletes the decoded key file and the Firebase configuration file, even when a step failed.
4. **Tag the release.** It creates the tag `<version>(<build>)` on the released commit, for example `1.2.0(1)`, and pushes it. This is the only job that can write to the repository, and it has no access to the release secrets.

The `release_mode` input decides what happens after Apple approves the version. `automatic` (the default) releases it right away. `manual` keeps it in "Pending Developer Release" until you release it in App Store Connect.

Only one release runs at a time. A second run waits for the first one to finish.

## One-time setup

Do these steps once, before the first release.

### 1. Create an App Store Connect API key

1. In App Store Connect, open **Users and Access > Integrations > App Store Connect API** and select **Team Keys**.
2. Create a key with the **Admin** role. Cloud-managed signing needs it: Xcode can only create and use the cloud-managed distribution certificate with an Admin key. With App Manager or Developer, the upload would work but the export step fails with a cloud signing permission error. There is no lower role that works for this setup.
3. Download the `.p8` file. Apple lets you download it only once.
4. Note the **Key ID** (next to the key) and the **Issuer ID** (above the key list).

Treat the `.p8` file like a password. Anyone who has it can manage the account's apps and certificates. Keep it out of the repository, and delete the downloaded file once it is stored in GitHub and in your password manager.

### 2. Create the `release` environment

1. In the GitHub repository, open **Settings > Environments** and create an environment named `release`.
2. Under **Deployment branches and tags**, choose **Selected branches and tags** and add the rule `main`. Runs from any other branch then cannot read the secrets.
3. Leave **Required reviewers** off.

### 3. Add the secrets to the environment

Add these four as **environment secrets** of `release`, not as repository secrets:

| Secret | Value |
|---|---|
| `ASC_KEY_ID` | The key's Key ID. |
| `ASC_ISSUER_ID` | The Issuer ID. |
| `ASC_KEY_P8_BASE64` | The `.p8` file, base64 encoded: `base64 -i AuthKey_XXXXXXXXXX.p8 \| pbcopy` |
| `GOOGLE_SERVICE_INFO_PLIST_BASE64` | The app's real `GoogleService-Info.plist`, base64 encoded: `base64 -i CoffeeTimer/iOS/Resources/GoogleService-Info.plist \| pbcopy` |

Paste the clipboard straight into GitHub, and don't save the encoded text anywhere else.

### 4. Check App Store Connect

The workflow does not answer these questions, so they must already be answered on the app in App Store Connect. They were answered for earlier versions, so normally there is nothing to do:

- **Content rights** (App Information): whether the app shows third-party content.
- **App Privacy**: the data the app collects. The app uses Firebase Analytics without the advertising identifier (`FirebaseAnalyticsWithoutAdIdSupport`) and Firebase Crashlytics, and it does not read the IDFA.
- **Age rating**: if Apple has added questions since the last release, App Store Connect asks for them before it accepts a submission.

Export compliance needs no answer at submission. The app's Info.plist sets `ITSAppUsesNonExemptEncryption` to `NO` (build setting `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption`), because the app's only encryption is HTTPS through Apple's networking APIs. Change it if the app ever adds its own encryption.

## How to release

1. Write `docs/release-notes/<version>.md` with a `## What's New` section that holds the App Store text in a fenced block. Copy the layout of `docs/release-notes/1.2.0.md`.
2. Merge everything for the release into `main`.
3. In GitHub, open **Actions > Release > Run workflow**. Keep the branch on `main`, enter the version (for example `1.2.0`), pick the release mode and start the run.
4. Wait for the run to finish. App Store Connect then shows the version as "Waiting for Review", and the repository has the new tag.

To check the What's New text before a release, run `bundle exec fastlane ios whats_new version:<version>`. It needs no App Store Connect access.

## How signing works

The project uses automatic signing with team `39M62N4WS5`. No certificate or provisioning profile is stored in the repository or in GitHub.

- The archive is built with `CODE_SIGNING_ALLOWED=NO`, then signed ad hoc with only the App ID entitlements (`application-identifier`, `com.apple.developer.team-identifier`, `get-task-allow` = false). This way the runner needs no development certificate. A normal signed archive would make Xcode create a new development certificate on every fresh runner.
- The export runs `xcodebuild -exportArchive -allowProvisioningUpdates` with the API key. Xcode signs the app with a cloud-managed Apple Distribution certificate (its private key stays with Apple) and creates or downloads the App Store provisioning profile.

CoffeeTimer has no capabilities, so those App ID entitlements are all it needs. If you add a capability (push notifications, App Groups, iCloud, ...), add its entitlements to `archive_app` in `fastlane/Fastfile`, or the exported app will be missing them.

## If a run fails

Open the failed run, find the first red step and read its log. What to do depends on where it stopped:

| Stopped at | State in App Store Connect | What to do |
|---|---|---|
| Check inputs or Unit tests | Nothing changed. | Fix the cause on `main` and run the workflow again. |
| Archive or export | Nothing changed. | Fix the cause and run again. Export errors about permissions or certificates usually mean the key is not Admin or a secret is wrong. |
| Upload or waiting for processing | The build may be uploaded. | Run again. The next run uses the next build number, so it never clashes with a build that did arrive. An extra unused build does no harm. |
| "review submission in progress" or "unsent review submission" (right after the build number step) | Nothing changed by this run. | An earlier submission is still open. In App Store Connect, open the app's **App Review** page, open that submission and remove it (or remove the version from it). Then run again. |
| Submit for review | The build is processed. The version may exist with What's New set, and an unsent review submission may hold it. | Read the error first. If App Store Connect asks for an answer (content rights, age rating, App Privacy), answer it there. Then either submit the version by hand in App Store Connect and create the tag yourself (below), or remove the unsent submission on the **App Review** page and run again. |
| Tag the release | The version is submitted. | Create the tag by hand: `git tag "<version>(<build>)" <commit>` and `git push origin "<version>(<build>)"`. The build number is in the log of the `release` job. Don't run the workflow again for this. |

If Apple rejects the version, fix the problem on `main`. Then remove the rejected submission on the app's **App Review** page in App Store Connect, and run the workflow again with the same version. It uploads a new build with the next build number, submits it, and tags that commit. Without the removal, the run stops at the check in step 3.2.

To cancel a submission, remove it from review in App Store Connect. The workflow never cancels or releases anything after submission.

## Rules for agents

Agents may edit the pipeline files (`.github/workflows`, `fastlane`, `Gemfile`, `Gemfile.lock`). They never run the release workflow, never call App Store Connect, and never handle signing assets or secrets.
