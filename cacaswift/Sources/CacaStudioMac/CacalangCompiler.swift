import Foundation

/// Optional cacalang integration — the Swift counterpart to Caca.VM.Studio's
/// `#if CACALANG_SUPPORT` (MainForm.cs's ResolveToCil). There's no Swift port
/// of cacalang's compiler, so instead of a compile-time project reference,
/// this shells out to cacalang's own CLI, discovered at runtime via the same
/// sibling-checkout convention used everywhere else in this session: an env
/// var override, else a `../cacalang` checkout next to this repo with a
/// built `caca` CLI. Absent either, `.caca` support is simply not offered —
/// a runtime version of the same conditional the C# side expresses at
/// compile time. Source-level debugging (the CIL instruction currently
/// executing shown alongside its cacalang source line) works from this
/// runtime CLI boundary too, via the `<output>.linemap` sidecar `compile`
/// reads below — see `Result.lineMap` and DebugSession.currentSourceLine.
enum CacalangCompiler {
    struct Result {
        var cilSource: String?
        var diagnostics: String?
        /// (byte offset, 1-based cacalang source line) pairs, ascending by
        /// offset — read from the `<output>.linemap` sidecar `build --target
        /// cacavm` writes alongside the .cil text (see cacalang's
        /// Caca.Cli/Program.cs). Empty on a failed compile, or if the CLI is
        /// too old to write the sidecar at all — a debugger with no map just
        /// shows CIL alone, the same as debugging a .cil file directly.
        var lineMap: [(byteOffset: Int, sourceLine: Int)] = []
    }

    /// Locates cacalang's own bundled samples directory (`cacalang/samples/
    /// *.caca` in the cacasoft monorepo) — the same files cacalang's own
    /// test suite already verifies against `--target cacavm`, reused here
    /// as Load Example entries rather than separately-maintained copies
    /// that could silently drift out of sync with the compiler.
    ///
    /// A packaged .app carries its own copy (package-app.sh copies them to
    /// `Contents/Resources/cacalang-samples`), checked first: the checkout
    /// walk below starts from `#filePath`, a path baked in at compile time
    /// that only exists on the machine the app was built on.
    static func findSamplesDir() -> URL? {
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("cacalang-samples") {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: bundled.path, isDirectory: &isDirectory), isDirectory.boolValue {
                return bundled
            }
        }

        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while dir.pathComponents.count > 1 {
            if dir.lastPathComponent == "cacaswift" {
                let candidate = dir.deletingLastPathComponent()
                    .appendingPathComponent("cacalang/samples")
                var isDirectory: ObjCBool = false
                let exists = FileManager.default.fileExists(atPath: candidate.path, isDirectory: &isDirectory)
                return (exists && isDirectory.boolValue) ? candidate : nil
            }
            dir = dir.deletingLastPathComponent()
        }
        return nil
    }

    /// Locates cacalang's CLI (from the `Caca.Cli` project). In order: the
    /// `CACALANG_CLI` override; the self-contained `caca` executable a
    /// packaged .app carries in `Contents/Resources/cacalang-cli` (see
    /// package-app.sh), which needs no .NET install; then a sibling
    /// checkout's built `caca.dll`, which is run through `dotnet`. See
    /// compile() for how the two kinds are launched.
    static func findCli() -> URL? {
        if let overridePath = ProcessInfo.processInfo.environment["CACALANG_CLI"] {
            let url = URL(fileURLWithPath: overridePath)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }

        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("cacalang-cli/caca"),
           FileManager.default.isExecutableFile(atPath: bundled.path) {
            return bundled
        }

        // Walk up from this source file to this package's root (cacaswift),
        // then look for a sibling `cacalang` checkout's built CLI.
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while dir.pathComponents.count > 1 {
            if dir.lastPathComponent == "cacaswift" {
                let cacalangRoot = dir.deletingLastPathComponent().appendingPathComponent("cacalang")
                let candidates = [
                    cacalangRoot.appendingPathComponent("src/Caca.Cli/bin/Debug/net10.0/caca.dll"),
                    cacalangRoot.appendingPathComponent("src/Caca.Cli/bin/Release/net10.0/caca.dll"),
                ]
                return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
            }
            dir = dir.deletingLastPathComponent()
        }
        return nil
    }

    /// Compiles a `.caca` file to CIL via `caca build --target cacavm <path>
    /// -o <tempfile>`, mirroring BuildCacaVm in cacalang's own Program.cs
    /// (writes the .cil text on success; diagnostics to stderr with a
    /// non-zero exit otherwise). A `caca.dll` is run as `dotnet <caca.dll>`;
    /// anything else is taken to be the native `caca` executable and run
    /// directly.
    static func compile(_ sourcePath: URL) -> Result {
        guard let cli = findCli() else {
            return Result(cilSource: nil, diagnostics:
                "cacalang CLI not found — package the app with package-app.sh (needs the .NET SDK), " +
                "set CACALANG_CLI to a caca executable or caca.dll, " +
                "or check out a sibling ../cacalang with `dotnet build src/Caca.Cli`.")
        }

        let tempOutput = FileManager.default.temporaryDirectory
            .appendingPathComponent("cacastudio-\(UUID().uuidString).cil")
        let tempLineMap = URL(fileURLWithPath: tempOutput.path + ".linemap")
        defer {
            try? FileManager.default.removeItem(at: tempOutput)
            try? FileManager.default.removeItem(at: tempLineMap)
        }

        let process = Process()
        let buildArguments = ["build", "--target", "cacavm", sourcePath.path, "-o", tempOutput.path]
        if cli.pathExtension.lowercased() == "dll" {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["dotnet", cli.path] + buildArguments
        } else {
            process.executableURL = cli
            process.arguments = buildArguments
        }
        let stderrPipe = Pipe()
        process.standardError = stderrPipe
        process.standardOutput = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return Result(cilSource: nil, diagnostics: "Could not launch the cacalang CLI: \(error.localizedDescription)")
        }

        if process.terminationStatus == 0, let cil = try? String(contentsOf: tempOutput, encoding: .utf8) {
            return Result(cilSource: cil, diagnostics: nil, lineMap: readLineMap(tempLineMap))
        }

        let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        let errText = String(data: errData, encoding: .utf8).flatMap { $0.isEmpty ? nil : $0 }
            ?? "cacalang build failed (exit \(process.terminationStatus))."
        return Result(cilSource: nil, diagnostics: errText)
    }

    /// Parses the "<byteOffset> <sourceLine>" sidecar `build --target
    /// cacavm` writes (see cacalang's Caca.Cli/Program.cs's BuildCacaVm) —
    /// one pair per line, ascending byte offset. Missing file or any
    /// malformed line just yields an empty map (an older cacalang CLI built
    /// before this sidecar existed shouldn't break debugging, only degrade
    /// it to CIL-only, same as debugging a .cil file directly).
    private static func readLineMap(_ path: URL) -> [(byteOffset: Int, sourceLine: Int)] {
        guard let text = try? String(contentsOf: path, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ")
            guard parts.count == 2, let offset = Int(parts[0]), let sourceLine = Int(parts[1]) else { return nil }
            return (byteOffset: offset, sourceLine: sourceLine)
        }
    }
}
