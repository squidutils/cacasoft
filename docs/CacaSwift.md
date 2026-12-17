# cacaswift (CacaStudioMac)

A native macOS SwiftUI port of Caca Studio — the same CIL/cacalang IDE as
`CacaVM/source/Caca.VM.Studio` (WinForms), rebuilt from scratch against a
from-scratch Swift VM engine (`CacaVMKit`), not a wrapper around the C# one.

## Download a prebuilt app

Prebuilt builds are attached to the
[GitHub Releases](https://github.com/squidutils/cacasoft/releases) as
`Caca-Studio-macOS-arm64.zip`. They need macOS 14 or later on an Apple
Silicon Mac (on an Intel Mac, build from source as below).

1. Download the zip and unzip it (double-click it in Finder).
2. Move `Caca Studio.app` wherever you like, `/Applications` included.
3. The app is ad-hoc signed, not notarized, so macOS refuses the first
   launch of a downloaded copy with "Apple could not verify ... is free of
   malware". Clear the quarantine flag once, recursively:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/Caca Studio.app"
   ```

   Use this command, not System Settings > Privacy & Security > **Open
   Anyway**: the bundled cacalang compiler is a separate executable inside
   the app, and while it is still quarantined macOS blocks it with the same
   warning the first time a `.caca` program is compiled.
4. Open it and pick an entry under **Examples** in the toolbar, then
   **Compile & Run** or **Debug**.

A prebuilt app is self-contained: the CIL editor, assembler, VM, debugger
and decompiler are in the main binary, and cacalang support travels in the
bundle as `Contents/Resources/cacalang-samples` (the programs behind
**Examples > cacalang**) and `Contents/Resources/cacalang-cli` (a
self-contained build of the compiler, so no .NET install is needed).

## Build from source

Requirements:

- macOS 14 or later.
- Swift 5.10 or later: Xcode 15.3+, or just the Command Line Tools
  (`xcode-select --install`). Check with `swift --version`.
- For cacalang (`.caca`) support: the .NET 10 SDK on `PATH`.
  `package-app.sh` uses it to bundle the compiler; without it the script
  says so and builds an app that can show `.caca` files but not compile
  them.

```sh
git clone https://github.com/squidutils/cacasoft
cd cacasoft/cacaswift
./package-app.sh
open "build/Caca Studio.app"
```

A copy you build yourself is not quarantined, so it opens without the
Gatekeeper step above. The sections below cover the pieces in more detail.

## Building and testing (headless, no bundle needed)

```sh
swift build   # builds CacaVMKit + the CacaStudioMac executable
swift test    # runs CacaVMKitTests, including the shared conformance
              # corpus in CacaVM/conformance/cases (see docs/CIL-Conformance-Suite)
```

`swift run CacaStudioMac` or running `.build/*/debug/CacaStudioMac`
directly both launch the app, but as a bare, unbundled Mach-O binary —
fine for iterating, but Finder/Spotlight/Dock/`open -a` won't recognize
it as an application, and SwiftUI Previews' Canvas won't work (that needs
an Xcode-managed build setting no plain SPM executable target has).

## Building the real .app

```sh
./package-app.sh          # release build, ad-hoc signed
./package-app.sh debug    # debug build instead
open "build/Caca Studio.app"
```

This assembles `build/Caca Studio.app` (a real `Contents/{MacOS,
Resources, Info.plist}` bundle, ad-hoc codesigned so Gatekeeper doesn't
object locally) from the plain `swift build` output — `build/` is
gitignored, same as `.build/`; rerun the script after any source change,
there's no separate "install" step.

## Cutting a release

The version is `CFBundleShortVersionString` in `package-app.sh`. Build the
bundle from a clean checkout of the commit being released, zip it with
`ditto` (plain `zip` drops the metadata the code signature covers), and
attach the zip to a GitHub release:

```sh
./package-app.sh
ditto -c -k --keepParent "build/Caca Studio.app" build/Caca-Studio-macOS-arm64.zip
gh release create cacastudio-mac-v0.1.0 build/Caca-Studio-macOS-arm64.zip \
  --title "Caca Studio for macOS 0.1.0" --notes "..."
```

The binary and the bundled compiler are built for the host architecture
only, hence `arm64` in the asset name when built on Apple Silicon. Build on
a machine with the .NET 10 SDK, or the release ships without the cacalang
compiler. The bundled .NET runtime makes the zip about 33 MB.

## Xcode

`open .` (or `open Package.swift`) opens the package in Xcode for editing
and debugging. Canvas Previews don't work for the executable target for
the reason above — use `Cmd+R` or the packaged `.app` instead.
