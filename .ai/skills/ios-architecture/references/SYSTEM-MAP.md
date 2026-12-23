# System Map: What You Are Editing

Detailed map of file locations and responsibilities.

## App Bootstrap and Core

- `Adamant/App/AppDelegate.swift` — App lifecycle entry point
- `Adamant/App/DI/AppAssembly.swift` — Main DI assembly
- `Adamant/App/DI/AppContainer.swift` — DI container setup
- `Adamant/App/SceneDelegate.swift` — Window and scene lifecycle
- `Adamant/App/MainInterface.swift` — Tabs, login, navigation from links and push notifications

## Service Layer

- `Adamant/ServiceProtocols/*` — Service protocol definitions
- `Adamant/Services/*` — Service implementations
- Module-specific assemblies — Feature DI registration

## Feature Modules

- `Adamant/Modules/Chat/` — Chat and messaging
- `Adamant/Modules/Wallets/` — Multi-wallet functionality
- `Adamant/Modules/Settings/` — App settings
- `Adamant/Modules/Account/` — Account management
- `Adamant/Modules/Login/` — Authentication flows
- `Adamant/Modules/ScreensFactory/` — Creates screens of all modules

## Shared Packages

- `CommonKit/` — Core utilities, API clients, crypto, networking
- `AdamantWalletsKit/` — Multi-blockchain wallet abstractions
- `BitcoinKit/` — Bitcoin-family blockchain support
- `FilesStorageKit/` — File persistence
- `FilesPickerKit/` — File selection UI
- `PopupKit/` — Popup and overlay UI
- `pckg/AdvancedContextMenuKit/` — Context menu of messages
- `pckg/VendoredUI/` — Small abandoned UI libraries

## Data Layer

- `Adamant/Adamant.xcdatamodeld/` — Core Data model, stored only in memory

## Extensions

- `NotificationServiceExtension/` — Push notification handling
- `MessageNotificationContentExtension/` — Message notification UI
- `TransferNotificationContentExtension/` — Transfer notification UI
- `NotificationsShared/` — Shared notification code

## Configuration and Build

- `Adamant.xcodeproj/` — Xcode project
- `Adamant.xcworkspace/` — Workspace to open; `xcshareddata/swiftpm/Package.resolved` pins versions of dependencies
- `Package.swift` files — Dependencies of local packages; dependencies of the app itself are in the project
- `Makefile`, `scripts/` — Development commands
- `Templates/` — Templates of mocks and secrets
- `.github/workflows/ci.yml` — Build and tests on two versions of Xcode

## Utilities and Helpers

- `Adamant/Helpers/` — Helper utilities
- `Adamant/Utilities/` — Common utilities
- `Adamant/SharedViews/` — Reusable UI components

## Resources

- `Adamant/Assets/` — Images, colors, assets
- `CommonKit/Sources/CommonKit/Assets/Localization/` — Strings (ar, de, en, es, fr, ja, ru, zh)
- `Adamant/*.lproj/` — Texts of system dialogs
