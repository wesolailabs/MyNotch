# MyNotch for macOS

[Download for Apple Silicon](https://github.com/wesolailabs/MyNotch/releases/latest) · [Website](https://mynotch.wesolai.com/) · [Español](../README.md)

Move the pointer to the top of your screen to control playback, check your next meeting, jot down notes or share files. Macs without a notch can display a virtual island.

## Install

Build 19 requires macOS 14 or later and Apple Silicon. Download the DMG from Releases, quit any previous version, and drag MyNotch to Applications. Use the gear in the island to select English and choose your features.

The app is development-signed and has not been notarized by Apple. macOS may block it. See [Apple’s guidance](https://support.apple.com/en-us/102445). To verify the download, save the DMG and its SHA-256 file in the same folder and run `shasum -a 256 -c MyNotch-0.1.6-build19.dmg.sha256` there.

## Optional features

Calendar, Bluetooth, local networking and automation permissions depend on the features you enable. Clipboard history can contain sensitive data.

Face Unlock uses the separate [Glance application](https://github.com/jonnyoo/glance) and your Mac’s camera. Glance requires macOS 15 or later. It is not Apple Face ID and does not provide equivalent security. We do not recommend it on shared computers or where others can access the device. Glance and its models are excluded from this release.

## Build

Install Xcode, its command line tools and CMake. Clone with `git clone --recurse-submodules https://github.com/wesolailabs/MyNotch.git`, enter the MyNotch directory and run `zsh scripts/build.sh`. Run `zsh scripts/test.sh IslandTests` for the island regression tests.

[License](../LICENSE) · [Security](../SECURITY.md) · [Contributing](../CONTRIBUTING.md)
