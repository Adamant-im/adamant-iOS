#!/bin/bash
#
# Runs UI tests with the demo server, no real accounts or nodes are used.
#
#   scripts/ui_tests.sh -destination 'platform=iOS Simulator,name=iPhone 17'
#
# All arguments go to xcodebuild. Pass variables to the tests with the prefix TEST_RUNNER_,
# see AdamantUITests/DemoTests.swift

set -euo pipefail
cd "$(dirname "$0")/.."

python3 -m venv build/venv
build/venv/bin/pip install --quiet --disable-pip-version-check pynacl==1.6.2 pillow==13.0.0

build/venv/bin/python scripts/demo_server.py &
trap 'kill $!' EXIT

xcodebuild test \
    -workspace Adamant.xcworkspace -scheme Adamant.UITests \
    -skipMacroValidation -skipPackagePluginValidation \
    "$@"
