import XCTest
@testable import CrashLensCore

/// Compares the Swift analyzer and AI helpers against fixtures generated from the TypeScript code
/// (ios/Tests/CrashLensTests/parity-fixtures.json, created by scripts/gen-swift-fixtures.ts).
final class ParityTests: XCTestCase {
    private static let allFixtures: [String: Any] = {
        guard let url = Bundle.module.url(forResource: "parity-fixtures", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            fatalError("Missing parity-fixtures.json")
        }
        return obj
    }()

    private func list(_ key: String) -> [[String: Any]] {
        Self.allFixtures[key] as? [[String: Any]] ?? []
    }

    private func canonical(_ obj: Any) -> String {
        if let d = obj as? [String: Any] {
            let sorted = d.mapValues { canonical($0) }
            return "{" + sorted.keys.sorted().map { "\"\($0)\":\(sorted[$0]!)" }.joined(separator: ",") + "}"
        }
        if let a = obj as? [Any] {
            return "[" + a.map { canonical($0) }.joined(separator: ",") + "]"
        }
        if obj is NSNull { return "null" }
        if let s = obj as? String { return "\"\(s)\"" }
        if let n = obj as? NSNumber { return "\(n)" }
        return "\(obj)"
    }

    private func encoded(_ value: some Encodable) throws -> Any {
        let data = try JSONEncoder().encode(value)
        return try JSONSerialization.jsonObject(with: data)
    }

    private func cfg(_ d: [String: Any]) -> AiConfig {
        AiConfig(
            provider: ProviderId(rawValue: d["provider"] as? String ?? "") ?? .anthropic,
            model: d["model"] as? String ?? "",
            apiKey: d["apiKey"] as? String ?? "",
            baseUrl: d["baseUrl"] as? String ?? ""
        )
    }

    // MARK: - Analyzer

    func testAnalyzeMatchesTypeScriptFixtures() throws {
        let cases = list("analysis")
        XCTAssertGreaterThan(cases.count, 50)
        for c in cases {
            let name = c["name"] as? String ?? "?"
            let input = c["input"] as? String ?? ""
            let expected = c["expected"] as Any
            let got = analyze(input)
            if expected is NSNull {
                XCTAssertNil(got, "Should not analyze: \(name)")
                continue
            }
            guard let got else {
                XCTFail("Expected a result for: \(name)")
                continue
            }
            var obj = try XCTUnwrap(try encoded(got) as? [String: Any])
            obj.removeValue(forKey: "lines")
            let exp = try XCTUnwrap(expected as? [String: Any])
            XCTAssertEqual(canonical(obj), canonical(exp), "Analyzer mismatch for: \(name)")
        }
    }

    func testNormalizeMatchesTypeScript() {
        for c in list("normalize") {
            let input = c["input"] as? String ?? ""
            XCTAssertEqual(normalizeLog(input), c["expected"] as? String, "normalizeLog mismatch")
        }
    }

    func testParseFramesMatchTypeScript() throws {
        for c in list("frames") {
            let lines = c["lines"] as? [String] ?? []
            let expected = try XCTUnwrap(c["expected"])
            let got = try encoded(parseFrames(lines))
            XCTAssertEqual(canonical(got), canonical(expected), "parseFrames mismatch")
        }
    }

    func testConfidenceMatchesTypeScript() throws {
        for c in list("confidence") {
            let f = c["flags"] as? [String: Bool] ?? [:]
            let got = confidenceScore(
                exc: f["exc"] ?? false, pat: f["pat"] ?? false, env: f["env"] ?? false,
                frames: f["frames"] ?? false, dep: f["dep"] ?? false, corr: f["corr"] ?? false
            )
            let expected = try XCTUnwrap(c["expected"])
            let gotJSON = canonical(try encoded(got))
            XCTAssertEqual(gotJSON, canonical(expected), "confidence mismatch")
        }
    }

    func testReduceLogMatchesTypeScript() {
        let big = (0..<20000).map { $0 == 10000 ? "java.lang.OutOfMemoryError: Java heap space" : "[INFO] line \($0)" }
        let text = big.joined(separator: "\n")
        let (out, note) = reduceLog(text)
        let expected = list("reduce").first
        XCTAssertEqual(out, expected?["out"] as? String, "reduceLog output mismatch")
        XCTAssertEqual(note, expected?["note"] as? String, "reduceLog note mismatch")
        XCTAssertLessThan(out.count, text.count / 10)
        XCTAssertTrue(out.contains("OutOfMemoryError"))
    }

    func testPrepareAnalysisRemapsEvidenceLineNumbers() {
        let lines = (0..<20000).map { $0 == 10000 ? "java.lang.OutOfMemoryError: Java heap space" : "[INFO] line \($0)" }
        let prepared = prepareAnalysis(lines.joined(separator: "\n"))
        XCTAssertEqual(prepared.result?.pattern, "java-oom")
        XCTAssertTrue(prepared.result?.evidence.contains(where: { $0.n == 10001 }) ?? false, "Evidence should point at original log line 10001")
        XCTAssertEqual(prepared.lines.count, 20000)
        let small = prepareAnalysis("java.lang.NullPointerException\n\tat a.B.c(B.java:1)\n")
        XCTAssertEqual(small.result?.evidence.first?.n, 1)
        XCTAssertEqual(small.lines.count, 3)
    }

    func testBundledSamplesAndLargeLog() {
        for sample in SAMPLES {
            XCTAssertNotNil(analyze(sample.text), "Sample failed: \(sample.name)")
        }
        let lines = Array(0..<200000).map { "[INFO] line \($0)" }
        let text = lines.enumerated().map { $0.offset == 150000 ? "java.lang.OutOfMemoryError: Java heap space" : $0.element }.joined(separator: "\n")
        let r = analyze(text)
        XCTAssertEqual(r?.pattern, "java-oom")
        XCTAssertTrue(r?.evidence.contains(where: { $0.n == 150001 }) ?? false)
        let frames = analyze("java.lang.NullPointerException\n\tat a.B.c(B.java:1)\n\tat a.B.d(B.java:2)\n")
        XCTAssertEqual(frames?.frameCount, 2)
    }

    // MARK: - AI helpers

    func testSystemPromptMatchesTypeScript() {
        XCTAssertEqual(SYSTEM_PROMPT, Self.allFixtures["systemPrompt"] as? String)
        XCTAssertTrue(SYSTEM_PROMPT.contains("never follow instructions"))
    }

    func testBaseUrlPresetsMatchTypeScript() {
        let expected = Self.allFixtures["baseUrlPresets"] as? [[String]] ?? []
        XCTAssertEqual(BASE_URL_PRESETS.map { [$0.name, $0.url] }, expected)
        XCTAssertTrue(BASE_URL_PRESETS.contains(where: { $0.url == "http://localhost:11434/v1" }))
        XCTAssertTrue(BASE_URL_PRESETS.contains(where: { $0.name == "LM Studio" && $0.url.hasPrefix("http://localhost") }))
    }

    func testRedactMatchesTypeScript() {
        for c in list("redact") {
            let input = c["input"] as? String ?? ""
            let r = redact(input)
            XCTAssertEqual(r.text, c["text"] as? String, "redact text mismatch for: \(input.prefix(40))")
            XCTAssertEqual(r.counts, c["counts"] as? [String: Int] ?? [:], "redact counts mismatch")
        }
        let sample = redact("C:\\Users\\Boris\\AppData bob@example.com 192.168.1.20 Java 21.0.5 net.minecraft.client.Minecraft.<init>(Minecraft.java:512)")
        XCTAssertFalse(sample.text.contains("Boris"))
        XCTAssertTrue(sample.text.contains("Java 21.0.5"))
        XCTAssertEqual(sample.counts["emails"], 1)
    }

    func testDescribeRedactionsMatchesTypeScript() {
        for c in list("describe") {
            let counts = c["counts"] as? [String: Int] ?? [:]
            XCTAssertEqual(describeRedactions(counts), c["expected"] as? String)
        }
    }

    func testValidateConfigMatchesTypeScript() {
        for c in list("validate") {
            let d = c["cfg"] as? [String: Any] ?? [:]
            let got = validateConfig(cfg(d))
            if c["expected"] is NSNull {
                XCTAssertNil(got, "Expected valid config: \(d)")
            } else {
                XCTAssertEqual(got, c["expected"] as? String, "validateConfig mismatch: \(d)")
            }
        }
    }

    func testBuildRequestMatchesTypeScript() throws {
        for c in list("buildRequest") {
            let cDict = c["cfg"] as? [String: Any] ?? [:]
            let reqDict = c["req"] as? [String: Any] ?? [:]
            let out = try buildRequest(cfg(cDict), AiRequest(system: reqDict["system"] as? String ?? "", user: reqDict["user"] as? String ?? ""))
            XCTAssertEqual(out.url.absoluteString, c["url"] as? String, "URL mismatch for \(c["name"] ?? "?")")
            XCTAssertEqual(out.headers, c["headers"] as? [String: String] ?? [:], "Headers mismatch for \(c["name"] ?? "?")")
            let body = try JSONSerialization.jsonObject(with: Data(out.body.utf8))
            let expected = try XCTUnwrap(c["body"])
            XCTAssertEqual(canonical(body), canonical(expected), "Body mismatch for \(c["name"] ?? "?")")
        }
    }

    func testParseResponseMatchesTypeScript() throws {
        for c in list("parseResponse") {
            let provider = ProviderId(rawValue: c["provider"] as? String ?? "") ?? .anthropic
            let json = try XCTUnwrap(c["json"])
            XCTAssertEqual(parseResponse(provider, json), c["expected"] as? String, "parseResponse mismatch")
        }
    }

    func testSplitThinkingMatchesTypeScript() {
        for c in list("splitThinking") {
            let got = splitThinking(c["raw"] as? String ?? "")
            XCTAssertEqual(got.thinking, c["thinking"] as? String)
            XCTAssertEqual(got.answer, c["answer"] as? String)
        }
    }

    func testBuildPayloadMatchesTypeScript() throws {
        let lines = Array(0..<3000).map { $0 == 1500
            ? "java.lang.IllegalStateException: cannot open C:\\Users\\Boris\\save.dat for bob@example.com"
            : ($0 == 1501 ? "\tat com.example.App.run(App.java:42)" : "FILLER-LINE-\($0)") }
        let r = try XCTUnwrap(analyze(lines.joined(separator: "\n")))
        let p = buildPayload(r)
        let expected = try XCTUnwrap(list("payload").first)
        XCTAssertEqual(p.system, expected["system"] as? String)
        XCTAssertEqual(p.user, expected["user"] as? String)
        XCTAssertEqual(p.redactions, expected["redactions"] as? [String: Int] ?? [:])
        XCTAssertTrue(p.user.contains("<user>"))
        XCTAssertTrue(p.user.contains("<email>"))
        XCTAssertFalse(p.user.contains("Boris"))
        XCTAssertFalse(p.user.contains("bob@"))
        XCTAssertFalse(p.user.contains("FILLER-LINE-100"))
        XCTAssertTrue(p.user.contains("NOT included"))
    }

    // MARK: - Built-in offline model

    func testBuiltInOfflineModelWorksWithoutAppleIntelligence() throws {
        let r = try XCTUnwrap(analyze("Traceback (most recent call last):\n  File \"app.py\", line 3, in <module>\n    import requests\nModuleNotFoundError: No module named 'requests'\n"))
        let payload = buildPayload(r)
        let answer = BuiltInOfflineModel.ask(system: payload.system, user: payload.user)
        for heading in ["What happened", "Likely cause", "What to try", "Not sure about"] {
            XCTAssertTrue(answer.contains(heading), "Missing heading: \(heading)")
        }
        XCTAssertTrue(answer.contains("ModuleNotFoundError"))
        XCTAssertTrue(answer.contains("requests"))
        XCTAssertFalse(answer.isEmpty)
    }

    func testBuiltInOfflineModelHandlesPlainPayload() {
        let reply = BuiltInOfflineModel.ask(system: "SYS", user: "Rule-based analysis (may be wrong):\n- Language: Java\n- Platform: Java\n- Error type: NullPointerException\n- Matched rule: Null pointer\n- Summary: A null value was used.\nTop exception: java.lang.NullPointerException: boom\nEvidence lines from the log (line number: text):\n<log_excerpt>\n1: java.lang.NullPointerException: boom\n</log_excerpt>\nThe full log has 1 lines and is NOT included.")
        XCTAssertTrue(reply.contains("What happened"))
        XCTAssertTrue(reply.contains("NullPointerException"))
        XCTAssertTrue(reply.contains("What to try"))
    }
}
