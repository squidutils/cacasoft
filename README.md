# cacasoft

A virtual machine and a compiler that targets it, developed together as one
project.

- **CacaVM** — a register-based virtual machine: CIL (the Caca Intermediate
  Language), a two-pass assembler/decompiler, and Caca Studio, its IDE
  (WinForms on Windows, a native SwiftUI port on macOS).
- **cacalang** — a general-purpose, C-like language (`caca`) with four
  compiler backends: a .NET IL target, a C target (hosted and freestanding,
  down to a GRUB-bootable kernel), and CIL — the backend that lets Caca
  Studio open and step through `.caca` source directly, not just raw CIL.

```mermaid
flowchart LR
    caca[".caca source"] -->|Caca.Compiler| ast["syntax tree + types"]
    ast -->|IlEmitter| il[".NET IL"]
    ast -->|CEmitter| c["C (hosted / freestanding)"]
    ast -->|CilBackend| cil["CIL"]
    cil --> vm["CacaVM"]
    vm --> studio["Caca Studio"]
```

Each project can still be built and used on its own — CacaVM never requires
cacalang, and cacalang's IL/C backends never require CacaVM — but they are
developed as one repository so the CIL backend, the shared conformance
corpus, and the IDEs' `.caca` support stay in sync by construction rather
than by two repos' versions happening to line up.

This was originally two repositories joined by git submodules; both full
histories are now merged into this one (see the `CacaVM/` and `cacalang/`
commit history). The sibling-directory discovery convention both codebases
use — walk up to a directory named `CacaVM`, then look for a sibling
`cacalang`, or vice versa — still works unmodified, since both remain real
sibling directories on disk.

## Repository layout

```mermaid
flowchart TD
    root["cacasoft/"]
    root --> CacaVM["CacaVM/ — the VM, WinForms IDE, assembler/decompiler"]
    root --> cacalang["cacalang/ — the caca compiler and its backends"]
    root --> cacaswift["cacaswift/ — native macOS/SwiftUI port of Caca Studio"]
    root --> docs["docs/ — all reference documentation"]
    root --> licenses["licenses/ — license texts for every component and dependency"]
    root --> sln["cacasoft.sln — one solution, every .NET project"]
```

## Clone

```sh
git clone https://github.com/Arawn-Davies/cacasoft
```

## Build

```sh
dotnet build cacasoft.sln
```

`cacasoft.sln` covers every .NET project in both `CacaVM/` and `cacalang/`,
including the shared `Caca.CilBackend`. Building `CacaVM/source/Caca.VM.Studio`
(or `cacaswift`, built separately via Swift Package Manager) automatically
picks up cacalang for `.caca` support, and cacalang's own `Caca.Tests`
automatically finds a built CacaVM CLI for its CacaVM-backend parity tests —
no configuration needed either direction.

```sh
dotnet test CacaVM/source/Caca.VM.Tests/Caca.VM.Tests.csproj
dotnet test cacalang/tests/Caca.Tests/Caca.Tests.csproj
```

### Caca Studio on macOS

The quickest way to try it is the prebuilt app on the
[Releases](https://github.com/squidutils/cacasoft/releases) page (macOS 14+,
Apple Silicon). To build it yourself you need Swift 5.10+ (Xcode 15.3+ or
the Command Line Tools), plus the .NET 10 SDK for cacalang support:

```sh
cd cacaswift
./package-app.sh
open "build/Caca Studio.app"
```

[docs/CacaSwift.md](docs/CacaSwift.md) has the full instructions, including
the one-off Gatekeeper step for a downloaded copy.

## Docker

`compose.yaml` runs the compiler, the tests and the boot toolchain
([docs/Cacalang-Boot.md](docs/Cacalang-Boot.md)) in containers, so the host
needs nothing but Docker. The source is mounted read-only; everything
produced lands in `out/` (git-ignored), which the containers see as `/out`.

Compile a sample to freestanding C, then boot it headless in QEMU (serial
port on stdio; the sleep gives GRUB and the kernel time to settle before
input arrives, see the known limitation in the boot doc):

```sh
docker compose run --rm caca build samples/primes.caca --target c-freestanding -o /out/primes.c
(sleep 10; echo 30) | docker compose run --rm -T boot primes.c
```

Run `boot` without `-T` to type into the program yourself (QEMU's
`Ctrl-A X` quits). Its exit status is the debug-exit device's: 1 after a
normal end, 3 after a runtime error.

Build a bootable ISO instead, written to `out/os.iso`:

```sh
docker compose run --rm iso primes.c
```

`caca` takes any CLI arguments (paths are relative to `cacalang/`; write
output under `/out`), e.g. `docker compose run --rm caca build
samples/fizzbuzz.caca --target cacavm -o /out/fizzbuzz.cil`.

Build and run both test suites in Release, as CI does (the C-backend tests
skip, as the SDK image has no C compiler):

```sh
docker compose run --rm test
```

Clean up:

```sh
docker compose --profile '*' down --rmi local --volumes
rm -rf out
```

## Documentation

Full reference documentation — the CIL specification, the standard library,
cacalang's language/grammar/CLI/architecture docs, and project overviews for
each component — lives in [`/docs`](docs) and is published to the
[GitHub Wiki](https://github.com/Arawn-Davies/cacasoft/wiki); start at
[docs/Home.md](docs/Home.md).

## License

CacaVM and cacaswift are released under the Clear BSD License; cacalang under
the MIT License. See [`/licenses`](licenses) for the full texts, including
third-party dependencies.
