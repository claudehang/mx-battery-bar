APP_NAME := MXBatteryBar
BUILD_DIR := build
APP_BUNDLE := $(BUILD_DIR)/$(APP_NAME).app
RELEASE_BIN := .build/release/$(APP_NAME)

.PHONY: build test icon app install run probe dist clean

build:
	swift build -c release

test:
	swift test

icon:
	swift Scripts/generate_icon.swift Resources

app: build
	@test -f Resources/AppIcon.icns || swift Scripts/generate_icon.swift Resources
	rm -rf "$(APP_BUNDLE)"
	mkdir -p "$(APP_BUNDLE)/Contents/MacOS" "$(APP_BUNDLE)/Contents/Resources"
	cp "$(RELEASE_BIN)" "$(APP_BUNDLE)/Contents/MacOS/$(APP_NAME)"
	cp Resources/Info.plist "$(APP_BUNDLE)/Contents/Info.plist"
	cp Resources/AppIcon.icns "$(APP_BUNDLE)/Contents/Resources/AppIcon.icns"
	codesign --force --deep --sign - "$(APP_BUNDLE)"
	@echo "Built $(APP_BUNDLE)"

install: app
	rm -rf "/Applications/$(APP_NAME).app"
	cp -R "$(APP_BUNDLE)" "/Applications/$(APP_NAME).app"
	@echo "Installed to /Applications/$(APP_NAME).app"

run: app
	open "$(APP_BUNDLE)"

probe:
	swift run $(APP_NAME) --probe

dist:
	bash Scripts/package_release.sh

clean:
	swift package clean
	rm -rf "$(BUILD_DIR)" dist
