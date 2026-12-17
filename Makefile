# Linkrate's tasks. `make check` runs everything CI runs.

SOURCES := Package.swift Sources Tests

.PHONY: setup lint format build test app run check clean

## Points git at the repo's hooks (a lint and format check before each
## commit). Run once after cloning.
setup:
	git config core.hooksPath .githooks

lint:
	xcrun swift-format lint --strict --recursive --parallel $(SOURCES)

format:
	xcrun swift-format format --in-place --recursive --parallel $(SOURCES)

build:
	swift build

test:
	swift test

## Builds build/Linkrate.app, signed ad hoc for this Mac.
app:
	scripts/bundle.sh debug

## Builds the app and opens it, quitting a copy that's already running.
run: app
	-pkill -x Linkrate
	open build/Linkrate.app

check: lint build test
	scripts/bundle.sh release

clean:
	rm -rf .build build
