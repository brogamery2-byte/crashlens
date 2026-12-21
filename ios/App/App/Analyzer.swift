import Foundation

// MARK: - Regex helpers

enum RX {
    static func first(_ re: NSRegularExpression, _ s: String) -> NSTextCheckingResult? {
        re.firstMatch(in: s, options: [], range: NSRange(s.startIndex..., in: s))
    }

    static func all(_ re: NSRegularExpression, _ s: String) -> [NSTextCheckingResult] {
        re.matches(in: s, options: [], range: NSRange(s.startIndex..., in: s))
    }

    static func test(_ re: NSRegularExpression, _ s: String) -> Bool {
        first(re, s) != nil
    }

    static func group(_ m: NSTextCheckingResult, _ i: Int, _ s: String) -> String? {
        guard i < m.numberOfRanges else { return nil }
        let r = m.range(at: i)
        guard r.location != NSNotFound, let range = Range(r, in: s) else { return nil }
        return String(s[range])
    }

    static func groups(_ m: NSTextCheckingResult, _ s: String) -> [String?] {
        guard m.numberOfRanges > 1 else { return [] }
        return (1..<m.numberOfRanges).map { group(m, $0, s) }
    }

    static func fullMatch(_ pattern: String, _ s: String, options: NSRegularExpression.Options = []) -> Bool {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return false }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, options: [], range: NSRange(location: 0, length: ns.length)) else { return false }
        return m.range == NSRange(location: 0, length: ns.length)
    }
}

// MARK: - Normalize

func normalizeLog(_ raw: String) -> String {
    let noCR = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    guard let ansi = try? NSRegularExpression(pattern: "\u{001B}\\[[0-9;]*m") else { return noCR }
    let ns = noCR as NSString
    let matches = ansi.matches(in: noCR, options: [], range: NSRange(location: 0, length: ns.length))
    guard !matches.isEmpty else { return noCR }
    let out = NSMutableString(string: noCR)
    for m in matches.reversed() { out.replaceCharacters(in: m.range, with: "") }
    return out as String
}

/// A reduced view of a very large log. `lines` holds the kept lines plus omission markers.
/// `map[k]` is the 1-based line number in the original log for `lines[k]`, or 0 for an omission marker.
struct ReducedLog {
    let lines: [String]
    let map: [Int]
    let note: String?
}

/// Shrinks very large logs to error-adjacent lines so the analysis stays responsive.
func reduceLogLines(_ t: String) -> ReducedLog {
    let lines = t.components(separatedBy: "\n")
    if t.count < 1_000_000 && lines.count < 8000 {
        return ReducedLog(lines: lines, map: Array(1...max(1, lines.count)), note: nil)
    }
    var keep = Set<Int>()
    let keepLine = clRegex(#"^\s+at |Caused by|Traceback|FATAL|fatal:|undefined reference"#)
    for (i, l) in lines.enumerated() {
        if i < 50 || i >= lines.count - 50 { keep.insert(i) }
        else if RX.test(ERRL, l.trimmingCharacters(in: .whitespacesAndNewlines)) || RX.test(keepLine, l) {
            for k in max(0, i - 1)...min(lines.count - 1, i + 1) { keep.insert(k) }
        }
    }
    var out: [String] = []
    var map: [Int] = []
    var last = -1
    for i in keep.sorted() {
        if i != last + 1 {
            out.append("… [\(i - last - 1) lines omitted] …")
            map.append(0)
        }
        out.append(lines[i])
        map.append(i + 1)
        last = i
    }
    let mb = String(format: "%.1f", Double(t.utf8.count) / 1_000_000.0)
    return ReducedLog(
        lines: out,
        map: map,
        note: "This log is \(mb) MB. CrashLens extracted the most relevant sections instead of loading the entire file into the analysis interface."
    )
}

/// Shrinks very large logs to error-adjacent lines and returns the reduced text.
func reduceLog(_ t: String) -> (text: String, note: String?) {
    let reduced = reduceLogLines(t)
    var o = reduced.lines.joined(separator: "\n")
    if reduced.note != nil && o.count > 1_000_000 {
        let head = String(o.prefix(500_000))
        let tail = String(o.suffix(500_000))
        o = head + "\n… [truncated] …\n" + tail
    }
    return (o, reduced.note)
}

/// The result of preparing a log for the Analyze button. `lines` are the full normalized log lines.
struct PreparedAnalysis {
    let result: AnalysisResult?
    let lines: [String]
}

/// Normalizes the log, uses a reduced view for very large logs so the phone stays fast, and maps
/// evidence line numbers back to the original log so "Show in original log" points at the right line.
func prepareAnalysis(_ raw: String) -> PreparedAnalysis {
    let normalized = normalizeLog(raw)
    let allLines = normalized.components(separatedBy: "\n")
    let reduced = reduceLogLines(normalized)
    guard reduced.note != nil else {
        return PreparedAnalysis(result: analyze(normalized), lines: allLines)
    }
    let reducedText = reduced.lines.joined(separator: "\n")
    if reducedText.count > 1_000_000 {
        // Too large to keep a reliable line map; analyze the full text instead.
        return PreparedAnalysis(result: analyze(normalized), lines: allLines)
    }
    let result = analyze(reducedText).map { remapLineNumbers($0, map: reduced.map) }
    return PreparedAnalysis(result: result, lines: allLines)
}

/// Rewrites line numbers in a result that was built from reduced text so they point at the original log.
func remapLineNumbers(_ r: AnalysisResult, map: [Int]) -> AnalysisResult {
    func original(_ n: Int) -> Int {
        n >= 1 && n <= map.count ? map[n - 1] : n
    }
    var out = r
    out.evidence = r.evidence.compactMap { e in
        let n = original(e.n)
        return n > 0 ? Evidence(n: n, t: e.t) : nil
    }
    out.exc = r.exc.map { (e: ExcLine) -> ExcLine in var copy = e; copy.n = original(copy.n); return copy }
    out.root = r.root.map { (e: ExcLine) -> ExcLine in var copy = e; copy.n = original(copy.n); return copy }
    out.frames = r.frames.map { (f: StackFrame) -> StackFrame in var copy = f; copy.n = original(copy.n); return copy }
    return out
}

// MARK: - Stack trace parsing

let ERRL = clRegex(#"^(?:Caused by: |Exception in thread "[^"]*" )?((?:[\w$]+\.)*[A-Z][\w$]*(?:Exception|Error))(?::\s?(.*))?$"#)

private let javaFrameRE = clRegex(#"^\s*at (?:[\w.]+/)?([\w.$<>]+)\.([\w$<>]+)\(([^():]+):(\d+)\)"#)
private let pyFrameRE = clRegex(#"^\s*File "([^"]+)", line (\d+), in (\S+)"#)
private let jsFrameRE = clRegex(#"^\s*at (?:(.+?) \()?((?:file://|/|[A-Za-z]:\\|\.)?[^\s()]+):(\d+):(\d+)\)?$"#)

func parseFrames(_ lines: [String]) -> [StackFrame] {
    var out: [StackFrame] = []
    for (i, l) in lines.enumerated() {
        if let m = RX.first(javaFrameRE, l) {
            out.append(StackFrame(language: "Java", file: RX.group(m, 3, l), line: Int(RX.group(m, 4, l) ?? ""),
                                  column: nil, function: RX.group(m, 2, l), className: RX.group(m, 1, l), n: i + 1))
        } else if let m = RX.first(pyFrameRE, l) {
            out.append(StackFrame(language: "Python", file: RX.group(m, 1, l), line: Int(RX.group(m, 2, l) ?? ""),
                                  column: nil, function: RX.group(m, 3, l), className: nil, n: i + 1))
        } else if let m = RX.first(jsFrameRE, l) {
            out.append(StackFrame(language: "JavaScript", file: RX.group(m, 2, l), line: Int(RX.group(m, 3, l) ?? ""),
                                  column: Int(RX.group(m, 4, l) ?? ""), function: RX.group(m, 1, l), className: nil, n: i + 1))
        }
    }
    return out
}

// MARK: - Language classifier

private let cGit1 = clRegex(#"^(fatal|error): |\[(remote )?rejected\]|CONFLICT \(|Permission denied \(publickey\)|Authentication failed|detached HEAD|Automatic merge failed"#)
private let cGit2 = clRegex(#"not a git repository|has no upstream branch|set-upstream-to"#, [.caseInsensitive])
private let cExcAny = clRegex(#"Exception|Traceback"#)
private let cSwift = clRegex(#"Terminating app due to uncaught exception|EXC_BAD_ACCESS|EXC_BAD_INSTRUCTION|EXC_CRASH \(SIGABRT\)|EXC_BREAKPOINT|Fatal error: (?:Index out of range|Unexpectedly found nil|Erroneously)|Thread \d+: Fatal error|NS(?:Invalid|Range|InternalInconsistency|Generic)Exception|Swift runtime failure"#)
private let cCpp = clRegex(#"undefined reference to|[Ss]egmentation fault|SIGSEGV|ld returned \d+|fatal error: [^\n]*No such file or directory|error: (?:'[^']+' undeclared|unknown type name|implicit declaration of function)"#)
private let cPy = clRegex(#"Traceback \(most recent call last\)|No module named|\b(ModuleNotFound|Import|Key|Index|Attribute|FileNotFound|Permission|Memory)Error\b"#)
private let cJavaLine = clRegex(#"\.java:\d+"#)
private let cJava1 = clRegex(#"\bjava\.[a-z]|\.java:\d+|(Exception|Error)\b.*\bnet\.minecraft|Fabric Loader|GLFW error|\[(?:Render thread|main|Server thread)/(?:INFO|WARN|ERROR|FATAL)\]|Mod resolution failed|Incompatible mods found|mandatory dependencies"#)
private let cJava2 = clRegex(#"(?:[a-z]+\.)+[A-Z]\w*(Exception|Error)"#)
private let cJs = clRegex(#"\b(Type|Reference|Syntax|Range)Error\b|Cannot read propert|ERR_MODULE_NOT_FOUND|Cannot find module|npm ERR!|ERR_REQUIRE_ESM|Cannot use import statement|error TS\d+|\bEACCES\b|\b(?:ENOENT|EADDRINUSE|ECONNREFUSED)\b|blocked by CORS policy|Failed to fetch|NetworkError when attempting|is not a function|UnhandledPromiseRejection|is not valid JSON|Unexpected end of JSON input"#)

func classifyLanguage(_ text: String, _ excs: [ExcLine], _ frames: [StackFrame]) -> Language {
    let names = excs.map { $0.name }.joined(separator: " ")
    if (RX.test(cGit1, text) || RX.test(cGit2, text)) && !RX.test(cExcAny, text) { return .git }
    if RX.test(cSwift, text) { return .swift }
    if RX.test(cCpp, text) { return .cpp }
    if (RX.test(cPy, text)) && !RX.test(cJavaLine, text) { return .python }
    if frames.contains(where: { $0.language == "Java" }) || RX.test(cJava1, text) || RX.test(cJava2, names) { return .java }
    if frames.contains(where: { $0.language == "JavaScript" }) || RX.test(cJs, text) { return .javascript }
    return .unknown
}

// MARK: - Environment detection

private let eMc = clRegex(#"minecraft|fabricloader|neoforge|org\.bukkit|io\.papermc"#, [.caseInsensitive])
private let eNeo = clRegex(#"neoforge"#, [.caseInsensitive])
private let eFabric = clRegex(#"fabric"#, [.caseInsensitive])
private let eQuilt = clRegex(#"quilt"#, [.caseInsensitive])
private let eForge = clRegex(#"minecraftforge|\bforge\b"#, [.caseInsensitive])
private let ePaper = clRegex(#"papermc|\bPaper\b"#)
private let eSpigot = clRegex(#"spigot"#, [.caseInsensitive])
private let eBukkit = clRegex(#"bukkit"#, [.caseInsensitive])
private let eMod = clRegex(#"^\t+([a-z][a-z0-9_-]+): .+? (\d[\w.+\-]*)$"#, [.anchorsMatchLines])
private let eNode = clRegex(#"npm ERR!|node:internal|ERR_MODULE_NOT_FOUND|Cannot find module|ERR_REQUIRE_ESM|\b(?:ENOENT|EADDRINUSE|ECONNREFUSED)\b"#)
private let eMixins = clRegex(#"Mixin apply failed|MixinApplyError|InvalidInjectionException|MixinTransformerError|Critical injection failure"#)

private let eMcVer1 = clRegex(#"Minecraft Version:\s*(\S+)"#)
private let eMcVer2 = clRegex(#"Minecraft (1\.\d+(?:\.\d+)?)"#)
private let eLoaderVer1 = clRegex(#"Fabric Loader\s+(\d[\w.\-+]*)"#)
private let eLoaderVer2 = clRegex(#"fabricloader[ -](\d[\w.\-+]*)"#, [.caseInsensitive])
private let eJava1 = clRegex(#"Java Version:\s*([\d._]+)"#)
private let eJava2 = clRegex(#"(?:openjdk|java) version "([^"]+)""#, [.caseInsensitive])
private let eJava3 = clRegex(#"Java (\d+(?:\.\d+)*)"#)
private let eOs1 = clRegex(#"Operating System:\s*(.+)"#)
private let eOs2 = clRegex(#"\bos\.name\W+(.+)"#)
private let eArch = clRegex(#"\((amd64|x86_64|aarch64|arm64|x86)\)"#)

private func firstGroup(_ text: String, _ regexes: [NSRegularExpression]) -> String? {
    for re in regexes {
        guard let m = RX.first(re, text) else { continue }
        let gs = RX.groups(m, text).compactMap { $0 }
        if let hit = gs.first(where: { !$0.isEmpty }) { return hit }
    }
    return nil
}

func detectEnv(_ text: String) -> Env {
    let mc = RX.test(eMc, text)
    var loader: String?
    if mc {
        if RX.test(eNeo, text) { loader = "NeoForge" }
        else if RX.test(eFabric, text) { loader = "Fabric" }
        else if RX.test(eQuilt, text) { loader = "Quilt" }
        else if RX.test(eForge, text) { loader = "Forge" }
        else if RX.test(ePaper, text) { loader = "Paper" }
        else if RX.test(eSpigot, text) { loader = "Spigot" }
        else if RX.test(eBukkit, text) { loader = "Bukkit" }
    }
    var mods: [Mod] = []
    for m in RX.all(eMod, text) {
        if mods.count >= 300 { break }
        if let id = RX.group(m, 1, text), let ver = RX.group(m, 2, text) { mods.append(Mod(id: id, version: ver)) }
    }
    return Env(
        mc: mc, loader: loader, mods: mods, node: RX.test(eNode, text),
        mcVer: firstGroup(text, [eMcVer1, eMcVer2]),
        loaderVer: firstGroup(text, [eLoaderVer1, eLoaderVer2]),
        java: firstGroup(text, [eJava1, eJava2, eJava3]),
        os: firstGroup(text, [eOs1, eOs2]),
        arch: firstGroup(text, [eArch]),
        mixins: RX.all(eMixins, text).count
    )
}

private let sMixinConfig = clRegex(#"([a-z][a-z0-9_-]+)\.mixins?\.json"#, [.caseInsensitive])
private let sIgnore = clRegex(#"^(fabric|minecraft|java|mixinextras|mixin)"#)

func suspectMod(_ text: String, _ frames: [StackFrame], _ mods: [Mod]) -> Suspect? {
    let ids = Set(mods.map { $0.id })
    var candidates: [(String, String)] = []
    for m in RX.all(sMixinConfig, text) {
        if let id = RX.group(m, 1, text) { candidates.append((id.lowercased(), "mixin config name")) }
    }
    for f in frames {
        for seg in (f.className ?? "").lowercased().split(separator: ".") {
            let s = String(seg)
            if ids.contains(s) { candidates.append((s, "stack frame package")) }
        }
    }
    guard let hit = candidates.first(where: { !RX.test(sIgnore, $0.0) }) else { return nil }
    return Suspect(id: hit.0, via: hit.1, version: mods.first(where: { $0.id == hit.0 })?.version)
}

// MARK: - Confidence

func confidenceScore(exc: Bool, pat: Bool, env: Bool, frames: Bool, dep: Bool, corr: Bool) -> Confidence {
    let raw: [(String, Int, Bool)] = [
        ("Known exception type", 25, exc),
        ("Matched a specific error pattern", 25, pat),
        ("Known environment", 15, env),
        ("Relevant stack frame", 15, frames),
        ("Known dependency relationship", 10, dep),
        ("Corroborating evidence (2+ matching lines)", 10, corr),
    ]
    let items = raw.map { ConfidenceItem(label: $0.0, points: $0.1, ok: $0.2) }
    let score = items.reduce(0) { $0 + ($1.ok ? $1.points : 0) }
    return Confidence(score: score, items: items)
}

// MARK: - Analyze pipeline

func analyze(_ raw: String) -> AnalysisResult? {
    let text = normalizeLog(raw)
    let lines = text.components(separatedBy: "\n")

    var excs: [ExcLine] = []
    for (i, l) in lines.enumerated() {
        let t = l.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let m = RX.first(ERRL, t) else { continue }
        guard let name = RX.group(m, 1, t) else { continue }
        excs.append(ExcLine(n: i + 1, name: name, msg: RX.group(m, 2, t) ?? "", caused: t.hasPrefix("Caused by")))
    }

    let frames = parseFrames(lines)
    let language = classifyLanguage(text, excs, frames)
    let env = detectEnv(text)
    let platform = env.mc ? "Minecraft" : (env.node ? "Node.js" : language.rawValue)

    let top: ExcLine? = language == .python ? excs.last : (excs.first(where: { !$0.caused }) ?? excs.first)
    let causes = excs.filter { $0.caused }
    let root: ExcLine? = causes.last ?? top

    let pat = P.first { p in
        (p.lang.isEmpty || p.lang == language.rawValue)
            && (p.app == nil || p.app == platform)
            && RX.test(p.re, text)
            && (p.need == nil || RX.test(p.need!, text))
    }

    if pat == nil && top == nil { return nil }
    let p: Explanation = pat.map { Explanation(id: $0.id, n: $0.n, s: $0.s, y: $0.y, f: $0.f, a: $0.a, u: $0.u) } ?? genericExplanation(top)

    let firstCapture: String = {
        guard let pat = pat, let m = RX.first(pat.re, text), let g = RX.group(m, 1, text), !g.isEmpty else { return "<name>" }
        return g
    }()
    let sub: (String) -> String = { s in s.replacingOccurrences(of: "$1", with: firstCapture) }

    var evN = Set<Int>()
    if let top = top { evN.insert(top.n) }
    if let root = root { evN.insert(root.n) }
    for (i, l) in lines.enumerated() {
        if let pat = pat {
            if RX.test(pat.re, l) || (pat.need != nil && RX.test(pat.need!, l)) { evN.insert(i + 1) }
        }
    }
    let evidence: [Evidence] = evN.sorted().prefix(8).map { n in
        let line = lines[n - 1].trimmingCharacters(in: .whitespacesAndNewlines)
        return Evidence(n: n, t: String(line.prefix(300)))
    }

    let sus: Suspect? = env.mc ? suspectMod(text, frames, env.mods) : nil
    let conf = confidenceScore(
        exc: top != nil,
        pat: pat != nil,
        env: platform != language.rawValue || env.java != nil || env.mcVer != nil,
        frames: !frames.isEmpty,
        dep: (pat?.dep ?? 0) != 0,
        corr: evidence.count >= 2
    )

    let title: String = {
        if let top = top {
            return top.name.split(separator: ".").last.map(String.init) ?? top.name
        }
        return p.n
    }()

    return AnalysisResult(
        version: 1,
        title: title,
        language: language,
        platform: platform,
        errorType: title,
        severity: "error",
        summary: sub(p.s),
        why: sub(p.y),
        pattern: p.id,
        evidence: evidence,
        fixes: p.f.map { Fix(t: sub($0.t), d: $0.d, r: $0.r, w: sub($0.w), c: $0.c.map(sub)) },
        avoid: p.a,
        doc: p.u,
        conf: conf,
        env: env,
        frames: frames,
        frameCount: frames.count,
        sus: sus,
        exc: top,
        root: root,
        lines: lines
    )
}

let SAMPLES: [(name: String, text: String)] = [
    ("Java: NoClassDefFoundError (LWJGL)", "---- Minecraft Crash Report ----\nDescription: Initializing game\n\njava.lang.NoClassDefFoundError: org/lwjgl/sdl/SDL\n\tat net.minecraft.client.Minecraft.<init>(Minecraft.java:512)\n\tat net.minecraft.client.main.Main.main(Main.java:210)\nCaused by: java.lang.ClassNotFoundException: org.lwjgl.sdl.SDL\n\tat java.base/jdk.internal.loader.BuiltinClassLoader.loadClass(BuiltinClassLoader.java:641)\n\n-- System Details --\n\tMinecraft Version: 1.21.1\n\tOperating System: Windows 11 (amd64) version 10.0\n\tJava Version: 21.0.5, Microsoft\n"),
    ("Java: NullPointerException", "Exception in thread \"main\" java.lang.NullPointerException: Cannot invoke \"String.length()\" because \"name\" is null\n\tat com.example.app.UserService.format(UserService.java:42)\n\tat com.example.app.Main.main(Main.java:11)\n"),
    ("Java: OutOfMemoryError", "Exception in thread \"main\" java.lang.OutOfMemoryError: Java heap space\n\tat java.base/java.util.Arrays.copyOf(Arrays.java:3512)\n\tat com.example.Loader.readAll(Loader.java:88)\n"),
    ("Python: ModuleNotFoundError", "Traceback (most recent call last):\n  File \"app.py\", line 3, in <module>\n    import requests\nModuleNotFoundError: No module named 'requests'\n"),
    ("Python: KeyError", "Traceback (most recent call last):\n  File \"main.py\", line 14, in load\n    return cfg[\"database\"]\nKeyError: 'database'\n"),
    ("JavaScript: TypeError", "TypeError: Cannot read properties of undefined (reading 'map')\n    at renderList (/app/src/list.js:42:17)\n    at main (/app/src/index.js:8:3)\n"),
    ("JavaScript: ReferenceError", "ReferenceError: fetchUser is not defined\n    at init (/app/main.js:9:5)\n"),
    ("Minecraft: Fabric dependency error", "[main/ERROR]: Incompatible mods found!\nMod resolution failed\n - Mod 'Example Mod' (examplemod) 1.4.0 requires version 0.100.0 or later of fabric-api, which is missing!\nMinecraft 1.21.1, Fabric Loader 0.16.5, Java 21.0.5\n"),
    ("Minecraft: Mixin error", "---- Minecraft Crash Report ----\norg.spongepowered.asm.mixin.transformer.throwables.MixinTransformerError: An unexpected critical error was encountered\nCaused by: org.spongepowered.asm.mixin.injection.throwables.InvalidInjectionException: @Inject annotation on onRender could not find any targets matching in net.minecraft.client.gui.hud.InGameHud. [examplemod.mixins.json:HudMixin]\n\tat net.minecraft.client.gui.hud.InGameHud.render(InGameHud.java:100)\n\tat com.example.examplemod.mixin.HudMixin.onRender(HudMixin.java:21)\n-- System Details --\n\tMinecraft Version: 1.21.1\n\tJava Version: 21.0.5, Microsoft\n\tFabric Mods:\n\t\tfabricloader: Fabric Loader 0.16.5\n\t\texamplemod: Example Mod 1.4.0\n"),
    ("Minecraft: Java version mismatch", "Error: LinkageError occurred while loading main class net.fabricmc.loader.impl.launch.knot.KnotClient\njava.lang.UnsupportedClassVersionError: net/minecraft/client/main/Main has been compiled by a more recent version of the Java Runtime (class file version 65.0), this version of the Java Runtime only recognizes class file versions up to 61.0\n"),
]
