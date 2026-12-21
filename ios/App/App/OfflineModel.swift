import Foundation

/// Built-in offline answer writer. It works on every device, with no Apple Intelligence, no download,
/// no key and no network. It turns the already-analyzed payload into the same four headings that the
/// system prompt asks for. It is not a neural language model: it only explains the rule-based findings.
enum BuiltInOfflineModel {
    static let label = "Built-in offline model"

    /// Builds a plain-text second opinion from the payload text (system + user message).
    static func ask(system: String, user: String) -> String {
        let info = parse(user)
        var out: [String] = []

        out.append("What happened")
        var happened: [String] = []
        if let exc = info.exception, !exc.isEmpty {
            happened.append("The log reports: \(exc).")
        }
        if let summary = info.summary, !summary.isEmpty {
            happened.append(summary)
        }
        if happened.isEmpty {
            happened.append("CrashLens matched \(info.rule ?? "a rule") for \(info.errorType ?? "an error") in \(info.language ?? "this log").")
        }
        if let lang = info.language {
            let platform = info.platform.flatMap { $0 != lang ? $0 : nil }
            happened.append("Language: \(lang)\(platform.map { ", platform: \($0)" } ?? "").")
        }
        out.append(happened.joined(separator: " "))

        out.append("")
        out.append("Likely cause")
        var cause: [String] = []
        if let root = info.rootCause, !root.isEmpty, root != info.exception {
            cause.append("The root cause line is: \(root).")
        }
        if let rule = info.rule, !rule.isEmpty {
            cause.append("This matches the rule \"\(rule)\", so the error type is probably right.")
        }
        if !info.environment.isEmpty {
            cause.append("Environment: \(info.environment.joined(separator: "; ")).")
        }
        if let frame = info.frames.first {
            cause.append("The first stack frame is \(frame), so the failure starts there or in code it calls.")
        }
        if cause.isEmpty {
            cause.append("The excerpt does not contain enough detail to pick one cause. Check the first error line and the lines just before it.")
        }
        if !info.evidence.isEmpty {
            let numbers = info.evidence.map { String($0.n) }.joined(separator: ", ")
            cause.append("Evidence comes from log line\(info.evidence.count == 1 ? "" : "s") \(numbers).")
        }
        out.append(cause.joined(separator: " "))

        out.append("")
        out.append("What to try")
        out.append(contentsOf: steps(for: info))

        out.append("")
        out.append("Not sure about")
        var unsure: [String] = []
        if info.evidence.isEmpty && info.exception == nil {
            unsure.append("No exception line or evidence line was found in the excerpt.")
        } else {
            unsure.append("This built-in offline model only reads the short excerpt that CrashLens prepared, not the full log.")
        }
        unsure.append("It cannot run code or commands, and it can be wrong. Check each step against the evidence and your own code.")
        out.append(unsure.joined(separator: " "))

        return out.joined(separator: "\n")
    }

    // MARK: - Payload parsing

    struct EvidenceLine {
        let n: Int
        let text: String
    }

    struct Info {
        var language: String?
        var platform: String?
        var errorType: String?
        var rule: String?
        var summary: String?
        var exception: String?
        var rootCause: String?
        var environment: [String] = []
        var frames: [String] = []
        var evidence: [EvidenceLine] = []
        var errorText = ""
    }

    static func parse(_ payload: String) -> Info {
        var info = Info()
        info.errorText = payload
        var inEnvironment = false
        var inFrames = false
        var inEvidence = false
        for raw in payload.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line == "Environment:" { inEnvironment = true; inFrames = false; inEvidence = false; continue }
            if line == "Top stack frames:" { inEnvironment = false; inFrames = true; inEvidence = false; continue }
            if line == "Evidence lines from the log (line number: text):" { inEnvironment = false; inFrames = false; continue }
            if line == "<log_excerpt>" { inEnvironment = false; inFrames = false; inEvidence = true; continue }
            if line == "</log_excerpt>" { inEvidence = false; continue }
            if line.hasPrefix("- Language: ") { info.language = String(line.dropFirst("- Language: ".count)); continue }
            if line.hasPrefix("- Platform: ") { info.platform = String(line.dropFirst("- Platform: ".count)); continue }
            if line.hasPrefix("- Error type: ") { info.errorType = String(line.dropFirst("- Error type: ".count)); continue }
            if line.hasPrefix("- Matched rule: ") { info.rule = String(line.dropFirst("- Matched rule: ".count)); continue }
            if line.hasPrefix("- Summary: ") { info.summary = String(line.dropFirst("- Summary: ".count)); continue }
            if line.hasPrefix("Top exception: ") { info.exception = String(line.dropFirst("Top exception: ".count)); continue }
            if line.hasPrefix("Root cause: ") { info.rootCause = String(line.dropFirst("Root cause: ".count)); continue }
            if inEnvironment, line.hasPrefix("- ") {
                info.environment.append(String(line.dropFirst(2)))
                continue
            }
            if inFrames {
                if line.hasPrefix("Evidence") { inFrames = false; continue }
                if !line.isEmpty { info.frames.append(line); continue }
            }
            if inEvidence, let colon = line.firstIndex(of: ":"), let n = Int(line[..<colon]) {
                let text = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                info.evidence.append(EvidenceLine(n: n, text: text))
            }
        }
        return info
    }

    // MARK: - Steps

    private static func steps(for info: Info) -> [String] {
        let key = "\(info.errorType ?? "") \(info.rule ?? "") \(info.exception ?? "") \(info.errorText)".lowercased()
        var steps: [String] = []

        if key.contains("modulenotfound") || key.contains("no module named") {
            let module = firstMatch(#"No module named ['"]([\w.-]+)['"]"#, info.errorText) ?? "<module>"
            steps.append("1. Install the missing Python module:")
            steps.append("python -m pip install \(module)")
            steps.append("2. If you use a virtual environment, activate it first and run the install again.")
        } else if key.contains("outofmemory") || key.contains("java heap space") {
            steps.append("1. Give Java more memory in the launcher or start command (for example -Xmx4G).")
            steps.append("2. Close other memory-heavy apps and check that your mods or code do not keep very large lists or caches.")
        } else if key.contains("unsupportedclassversion") || key.contains("java version mismatch") || (info.errorType ?? "").contains("java-ver") {
            steps.append("1. Install the Java version that your Minecraft or Java app needs.")
            steps.append("2. Point the launcher at that Java version and start again.")
            steps.append("java -version")
        } else if key.contains("mixin") {
            steps.append("1. Find the mod named in the mixin config (for example modid.mixins.json) or in the stack frame.")
            steps.append("2. Update that mod to the build for your exact Minecraft version, or remove it temporarily and test.")
        } else if key.contains("depend") || key.contains("requires version") {
            steps.append("1. Read the line that names the missing dependency and its required version.")
            steps.append("2. Install that dependency for your Minecraft version, then start the game again.")
        } else if key.contains("permissionerror") || key.contains("permission denied") || key.contains("eacces") {
            steps.append("1. Check that your user account can read and write the file or folder named in the error.")
            steps.append("2. On macOS, Linux or a server, fix the owner or permissions, then run the command again.")
        } else if key.contains("enoent") || key.contains("filenotfound") || key.contains("no such file or directory") {
            let path = firstMatch(#"(?:open|No such file or directory:?)\s*['"]([^'"]+)['"]"#, info.errorText) ?? "the path in the error"
            steps.append("1. Check that this path exists and that the spelling is right: \(path)")
            steps.append("2. Create the file or folder, or change the path to the correct one, then run the command again.")
        } else if key.contains("eaddrinuse") || key.contains("address already in use") {
            steps.append("1. Find the program that already uses the port named in the error and stop it.")
            steps.append("2. Or start this program on a different port.")
        } else if key.contains("econnrefused") || key.contains("connection refused") || key.contains("econn") {
            steps.append("1. Start the server or service that this program tries to reach, and check the host and port.")
            steps.append("2. Check that a firewall does not block the connection, then try again.")
        } else if key.contains("cors") {
            steps.append("1. Allow this origin in the server's CORS headers (Access-Control-Allow-Origin).")
            steps.append("2. Or send the request through the same origin instead of calling the API from the page.")
        } else if key.contains("nullpointer") || key.contains("undefined") || key.contains("is not a function") || key.contains("cannot read propert") || key.contains("attributeerror") || key.contains("has no attribute") {
            steps.append("1. Look at the code named in the top stack frame.")
            steps.append("2. Add a null or undefined check before the value is used, then run the app again.")
        } else if key.contains("syntaxerror") || key.contains("json") || key.contains("ts2") || key.contains("error ts") {
            steps.append("1. Open the file and line named in the error and fix the syntax or type problem there.")
            steps.append("2. Check that the data is valid JSON before parsing it, then run the command again.")
        } else if key.contains("c/c++") || key.contains("undeclared") || key.contains("missing header") {
            steps.append("1. Check that the header or library named in the error is installed and on the include or library path.")
            steps.append("2. Fix the declaration or include and rebuild.")
        } else if key.contains("git") {
            steps.append("1. Read the first fatal or CONFLICT line and fix that repository problem.")
            steps.append("2. Run the git command again and check the output before you push.")
        } else if key.contains("swift") || key.contains("exc_bad_access") || key.contains("uncaught exception") || key.contains("fatal error") {
            steps.append("1. Open the crash report and find the first frame in your own app code.")
            steps.append("2. Check for a nil value, an index out of range or a force unwrap at that place, then test again.")
        } else if key.contains("minecraft") || key.contains("mc-") {
            steps.append("1. Read the first error line and identify the mod or loader named there.")
            steps.append("2. Match Minecraft, the loader and every mod to compatible versions, then start the game again.")
        } else {
            steps.append("1. Open the log line with the error (see the evidence above) and fix the cause at that place.")
            steps.append("2. Run the program or command again and check whether the same line changes or disappears.")
        }

        if let text = info.evidence.first?.text, !text.isEmpty, steps.count < 5 {
            steps.append("3. Start with this evidence line: \(text)")
        }
        steps.append("\(steps.filter { $0.hasPrefix("3.") }.isEmpty ? 3 : 4). If it still fails, share the lines around the error, not only the last line.")
        return steps
    }

    private static func firstMatch(_ pattern: String, _ text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)), m.numberOfRanges > 1 else { return nil }
        let r = m.range(at: 1)
        guard r.location != NSNotFound, let range = Range(r, in: text) else { return nil }
        return String(text[range])
    }
}
