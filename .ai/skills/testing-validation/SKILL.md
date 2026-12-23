---
name: testing-validation
description: Testing and validation requirements for ADAMANT iOS. Use when writing tests, validating changes, or ensuring code quality before commits.
license: Apache-2.0
compatibility: Xcode 26+, Swift, xcodebuild
metadata:
  project: adamant-ios
  domain: quality
---

# Testing and Validation

Testing requirements and validation procedures for ADAMANT iOS.

## Testing Philosophy

For any non-trivial change, report exactly what was run.

## Baseline Validation

Run before considering any change complete:

- **Build the project** without errors and new warnings: `make build`
- **Run unit tests**: `make test`
- **Run UI tests** when screens or networking are changed: `make uitest`
- **Check strings** when texts are changed: `make localizations`
- **Format changed files**: `make format`
- **Test on both iPhone and iPad simulators** when UI changes are involved
- **Test in both light and dark mode** when UI changes are involved
- **Test in Arabic** when the layout is changed, because it is mirrored

When Xcode isn't available locally, push a branch and open a pull request: `.github/workflows/ci.yml` builds the app and runs the tests on two versions of Xcode, and keeps the logs as artifacts

## Test Organization

- **Unit tests**: `AdamantTests/`
- **UI tests**: `AdamantUITests/`. They work with `scripts/demo_server.py`, which imitates all nodes. Add answers there when the app starts to use new requests
- **Test stubs and mocks**: `AdamantTests/Stubs/`
- **Generated mocks**: `AdamantTests/Stubs/Generated/`, made by Sourcery for protocols with the `// sourcery: AutoMockable` comment (`make mocks`). They are not in git. Xcode compiles only the mocks that exist before a build starts, so generate them again after changing a protocol
- **Test extensions**: `AdamantTests/Extensions/`

## Test Requirements

When adding or modifying code:

- **Add unit tests** for new service logic, especially security-critical paths
- **Add integration tests** for wallet operations when touching blockchain code
- **Mock external dependencies** using stubs from `AdamantTests/Stubs/`
- **Test error paths and edge cases**, not just happy paths
- **Perform manual testing on real devices** when possible for UI changes
- **Test with slow network conditions and offline scenarios** for network-dependent features

## Build Validation

- **Standard build**: Build and run in Xcode
- **Release build**: Test with Release configuration to catch optimization-related issues
- **Package dependencies**: Commit `Package.resolved` of the workspace after changing dependencies

## Edge Cases to Test

- Empty states
- Slow networks
- Large datasets
- Rapid user actions
- Network transitions (WiFi to cellular, offline to online)
- Memory warnings
- Background/foreground transitions

## Security-Critical Testing

When touching security-sensitive code:

- Verify no sensitive data is logged
- Test cryptographic operations with known test vectors
- Verify Keychain storage and retrieval
- Test error handling doesn't leak sensitive information
- Verify proper cleanup on logout/account deletion

## When to Use This Skill

Activate this skill when:

- Writing new tests
- Validating changes before commit
- Setting up CI/CD pipelines
- Investigating test failures
- Planning test coverage for new features
