SHELL := /bin/bash
.DEFAULT_GOAL := app

# Swift Testing lives in the Command Line Tools, but SwiftPM does not add its framework search
# paths for test targets on CLT-only installs. Full Xcode installs do not need these.
CLT_FRAMEWORKS := /Library/Developer/CommandLineTools/Library/Developer/Frameworks
CLT_LIBRARIES := /Library/Developer/CommandLineTools/Library/Developer/usr/lib

.PHONY: build app install dist test preview smoke clean

build:
	swift build

app:
	./scripts/build-app.sh

install: app
	./scripts/install.sh

dist:
	./scripts/package.sh

test:
	@if [ -d "$(CLT_FRAMEWORKS)" ] && ! xcode-select -p 2>/dev/null | grep -q '/Xcode'; then \
		echo "swift test (Command Line Tools flags)"; \
		swift test \
			-Xswiftc -F -Xswiftc "$(CLT_FRAMEWORKS)" \
			-Xlinker -F -Xlinker "$(CLT_FRAMEWORKS)" \
			-Xlinker -rpath -Xlinker "$(CLT_FRAMEWORKS)" \
			-Xlinker -rpath -Xlinker "$(CLT_LIBRARIES)"; \
	else \
		echo "swift test"; \
		swift test; \
	fi

preview:
	swift run Pokekute --export-preview docs/preview.png
	swift run Pokekute --export-character-preview Examples/Characters/ember.pokechar/character.json docs/ember-preview.png

smoke: app
	./scripts/smoke-test.sh dist/Pokekute.app

clean:
	rm -rf .build build dist
