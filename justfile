# Volumix — menu bar app built with SwiftPM + Xcode's toolchain (no .xcodeproj).

app := "build/Volumix.app"

default:
    @just --list

# Compile (debug) with Xcode's Swift toolchain
build:
    xcrun swift build

# Run the core unit tests
test:
    xcrun swift test

# Print the apps Volumix sees (no menu bar icon, no taps)
list: build
    .build/debug/Volumix --list

# Render the README screenshot from sample apps (no window, no taps)
screenshot: build
    mkdir -p build docs/images
    .build/debug/Volumix --screenshot build/menu.png
    cwebp -quiet -q 90 build/menu.png -o docs/images/menu.webp
    @echo "Wrote docs/images/menu.webp"

# Build the .app bundle (debug|release)
bundle config="release":
    scripts/bundle.sh {{config}}

# Build a debug bundle and launch it
run: (bundle "debug")
    pkill -x Volumix || true
    open "{{app}}"

# Launch the bundle with logs in this terminal
run-attached: (bundle "debug")
    pkill -x Volumix || true
    "{{app}}/Contents/MacOS/Volumix"

# Install a release build to ~/Applications
install: (bundle "release")
    pkill -x Volumix || true
    mkdir -p ~/Applications
    rm -rf ~/Applications/Volumix.app
    cp -R "{{app}}" ~/Applications/
    open ~/Applications/Volumix.app
    @echo "Installed ~/Applications/Volumix.app"

# Regenerate Resources/icon.icns from assets/icon.svg (needs Inkscape)
icons:
    scripts/make-icons.sh

# Format sources with swift-format (ships with Xcode)
fmt:
    xcrun swift-format format --in-place --recursive Sources Tests

clean:
    rm -rf .build build
