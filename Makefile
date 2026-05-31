SWIFT_BUILD_FLAGS ?= -c release

.PHONY: build test safari-cli clean

build:
	swift build $(SWIFT_BUILD_FLAGS)
	mkdir -p bin
	cp .build/release/safari-cli bin/safari-cli

test:
	swift test

safari-cli:
	swift run safari-cli $(ARGS)

clean:
	rm -rf .build bin
