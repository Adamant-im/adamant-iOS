WORKSPACE = Adamant.xcworkspace
SCHEME ?= Adamant.Dev
DESTINATION ?= platform=iOS Simulator,name=iPhone 17
SECRETS = CommonKit/Sources/CommonKit/AdamantSecret.swift
XCODEBUILD = xcodebuild -workspace $(WORKSPACE) -scheme $(SCHEME) -destination '$(DESTINATION)' \
	-skipMacroValidation -skipPackagePluginValidation

SHELL = /bin/bash

.DEFAULT_GOAL := help
.PHONY: help setup hooks mocks format build test uitest localizations wallets

help: ## Show the commands
	@grep -hE '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{ printf "  make %-14s %s\n", $$1, $$2 }'

setup: $(SECRETS) ## Install tools and create placeholder secrets
	@command -v brew > /dev/null || { echo "Install Homebrew first: https://brew.sh"; exit 1; }
	brew install sourcery xcbeautify
	$(MAKE) mocks

# The file of release builds is never overwritten
$(SECRETS):
	@cp Templates/AdamantSecret.swift.template $@
	@echo "Created $@ with placeholders"

hooks: ## Format staged files on every commit
	git config core.hooksPath .githooks

mocks: ## Generate mocks for tests
	sourcery --config .sourcery.yml

format: ## Format changed Swift files
	@{ git diff --name-only --diff-filter=ACMR HEAD -- '*.swift'; git ls-files --others --exclude-standard -- '*.swift'; } \
		| tr '\n' '\0' | xargs -0 xcrun swift-format format --in-place --configuration .swiftformat

build: $(SECRETS) ## Build the app
	set -o pipefail; $(XCODEBUILD) build | xcbeautify --quiet

test: $(SECRETS) mocks ## Run unit tests
	set -o pipefail; $(XCODEBUILD) test | xcbeautify

uitest: $(SECRETS) mocks ## Run UI tests with a demo server
	set -o pipefail; scripts/ui_tests.sh -destination '$(DESTINATION)' | xcbeautify

localizations: ## Check that all languages have all strings
	python3 scripts/check_localizations.py

wallets: ## Update coins, tokens and nodes from adamant-wallets
	python3 scripts/update_wallets.py
