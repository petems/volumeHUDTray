APP        := VolumeHUDTray.app
DERIVED    := build/DerivedData
BUILT_APP  := $(DERIVED)/Build/Products/Release/$(APP)
XCODEBUILD := xcodebuild -quiet -project volumeHUD.xcodeproj -scheme volumeHUD -destination 'generic/platform=macOS' -derivedDataPath $(DERIVED)

.PHONY: help build debug install run release site clean

help: ## Show this help
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

build: ## Build a signed Release app (needs a Developer ID identity)
	$(XCODEBUILD) -configuration Release build

debug: ## Build an ad-hoc signed Debug app (no Apple identity needed)
	$(XCODEBUILD) -configuration Debug build

install: build ## Build Release and copy it to /Applications
	-pkill -x VolumeHUDTray
	ditto "$(BUILT_APP)" "/Applications/$(APP)"

run: install ## Install and launch
	open "/Applications/$(APP)"

release: ## Build a signed (and notarized, if credentials are set) DMG: make release VERSION=1.2.3
	@test -n "$(VERSION)" || (echo "usage: make release VERSION=X.Y.Z" && exit 1)
	scripts/release.sh "$(VERSION)"

site: ## Serve the GitHub Pages site locally on http://localhost:8000
	python3 -m http.server 8000 --directory site

clean: ## Remove build output
	rm -rf build dist
