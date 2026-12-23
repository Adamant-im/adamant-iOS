# Contributing to ADAMANT Messenger for iOS

Issues and pull requests are welcome.
When contributing, prioritize security, privacy, decentralization, and compatibility with the existing ADAMANT protocol and user data.

Organization-wide issue forms, labels, and pull request conventions are maintained in [Adamant-im/.github](https://github.com/Adamant-im/.github).
AI agents working in this repository follow [AGENTS.md](AGENTS.md).

## Development setup

You need Xcode 26 or newer and [Homebrew](https://brew.sh).

```bash
git clone https://github.com/Adamant-im/adamant-iOS.git
cd adamant-iOS
make setup
open Adamant.xcworkspace
```

`make setup` installs Sourcery and xcbeautify, and creates `AdamantSecret.swift` with placeholders. Always open the workspace, not the project. Swift packages are downloaded by Xcode.

To run the app on your own device, choose your team and change the bundle identifiers and app groups in the target settings.

### Schemes

| Scheme            | Purpose                                                          |
| ----------------- | ---------------------------------------------------------------- |
| `Adamant.Dev`     | Development and tests. The app is installed next to the released one |
| `Adamant.Test`    | Builds for testers                                               |
| `Adamant.Release` | App Store builds                                                 |
| `Adamant.UITests` | UI tests, they need the demo server                              |

## Commands

| Task                                               | Command              |
| -------------------------------------------------- | -------------------- |
| Build the app                                      | `make build`         |
| Run unit tests                                     | `make test`          |
| Run UI tests with a demo server                    | `make uitest`        |
| Format changed Swift files                         | `make format`        |
| Format staged files on every commit                | `make hooks`         |
| Generate mocks after changing protocols            | `make mocks`         |
| Check that all languages have all strings          | `make localizations` |
| Update coins, tokens and nodes                     | `make wallets`       |

Use another simulator with `make test DESTINATION='platform=iOS Simulator,name=iPad Pro 13-inch (M5)'`.

CI builds the app and runs the tests with two versions of Xcode for every pull request.

## Demo server

`scripts/demo_server.py` answers instead of all nodes with made-up chats, balances and transactions, so UI tests and screenshots need neither real accounts nor the network. `make uitest` starts it. To use it by hand, run `python3 scripts/demo_server.py` (it needs `pynacl` and `pillow`) and add the launch argument `-demoServer http://127.0.0.1:8080/en-US` to the scheme. Only debug builds have this argument. The passphrase of the demo account is at the top of the script.

## App Store page

Texts are in `AppStore/metadata`. Pictures are attached to [releases](https://github.com/Adamant-im/adamant-iOS/releases) and are not stored in Git because of their size. To update them:

1. Run the "App Store screenshots" workflow and unpack both artifacts into `build/raw`
2. Run `scripts/app_store_screenshots.py build/raw` on a Mac: it adds frames and captions and saves the pictures to `AppStore/screenshots`
3. Attach an archive of this folder to the release

## Localization

Strings are in `CommonKit/Sources/CommonKit/Assets/Localization/<language>.lproj`, texts of system dialogs are in `Adamant/<language>.lproj`. English is the source language. A new string has to be added to all languages. `make localizations` finds missing and unused keys and wrong placeholders.

To add a language, also add a case to `Language` in CommonKit and the region to the project.

## Coins, tokens and nodes

Parameters of wallets and addresses of nodes are shared by all ADAMANT apps and come from [adamant-wallets](https://github.com/Adamant-im/adamant-wallets). Don't edit `JsonStore`, `Wallets.xcassets` and `WalletImages` by hand: change them there, then run `make wallets`. Update them before every release, because addresses of nodes change.

## Dependencies

Dependencies are Swift packages. Their exact versions are pinned in `Adamant.xcworkspace/xcshareddata/swiftpm/Package.resolved`. Prefer system frameworks to new dependencies, especially for cryptography and networking. Prefer releases that are at least a week old, and read the changes of libraries that work with keys.

`pckg/VendoredUI` contains small abandoned UI libraries that the app still uses.

## Branches and pull requests

- `develop` is the main branch, open pull requests to it
- `master` contains released versions
- Titles of commits and pull requests follow [Conventional Commits](https://www.conventionalcommits.org)

## Releases

1. Run `make wallets` and commit the changes
2. Set `MARKETING_VERSION` of all targets. `CURRENT_PROJECT_VERSION` has to be greater than in the previous build of the same version
3. Update `AppStore/metadata/*/release_notes.txt`, and the screenshots if the main screens changed
4. Merge to `develop`, then `develop` to `master`
5. Put the real `AdamantSecret.swift` in place. With placeholders, the update can't read what the released app stored in Keychain, and users have to log in again
6. Archive the `Adamant.Release` scheme, upload it to App Store Connect and check it in TestFlight on iPhone, iPad and Mac
7. Tag the commit with the version and publish the release on GitHub
