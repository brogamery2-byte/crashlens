import Foundation

/// Core data model for the native CrashLens app. The same shapes as src/analyzer/types.ts.
enum Language: String, Codable, CaseIterable {
    case java = "Java"
    case python = "Python"
    case javascript = "JavaScript"
    case swift = "Swift"
    case cpp = "C/C++"
    case git = "Git"
    case unknown = "Unknown"
}

struct StackFrame: Codable, Hashable {
    var language: String
    var file: String?
    var line: Int?
    var column: Int?
    var function: String?
    var className: String?
    var n: Int
}

struct ExcLine: Codable, Hashable {
    var n: Int
    var name: String
    var msg: String
    var caused: Bool
}

struct Mod: Codable, Hashable {
    var id: String
    var version: String
}

struct Env: Codable, Hashable {
    var mc: Bool
    var loader: String?
    var mods: [Mod]
    var node: Bool
    var mcVer: String?
    var loaderVer: String?
    var java: String?
    var os: String?
    var arch: String?
    var mixins: Int
}

struct Suspect: Codable, Hashable {
    var id: String
    var via: String
    var version: String?
}

struct Fix: Codable, Hashable {
    var t: String
    var d: String
    var r: String
    var w: String
    var c: String?
}

struct Explanation {
    let id: String
    let n: String
    let s: String
    let y: String
    let f: [Fix]
    let a: [String]
    let u: String?
}

struct ConfidenceItem: Codable, Hashable {
    var label: String
    var points: Int
    var ok: Bool
}

struct Confidence: Codable, Hashable {
    var score: Int
    var items: [ConfidenceItem]
}

struct Evidence: Codable, Hashable {
    var n: Int
    var t: String
}

struct AnalysisResult: Codable, Hashable {
    var version: Int
    var title: String
    var language: Language
    var platform: String
    var errorType: String
    var severity: String
    var summary: String
    var why: String
    var pattern: String
    var evidence: [Evidence]
    var fixes: [Fix]
    var avoid: [String]
    var doc: String?
    var conf: Confidence
    var env: Env
    var frames: [StackFrame]
    var frameCount: Int
    var sus: Suspect?
    var exc: ExcLine?
    var root: ExcLine?
    var lines: [String]
}

/// Saved analysis entry in History.
struct HistoryEntry: Codable, Identifiable, Hashable {
    var id: String
    var ts: Double
    var title: String
    var language: String
    var application: String
    var errorType: String
    var summary: String
    var confidence: Int
    var log: String?
}

/// Export shape used by "Copy as JSON".
struct ExportReport: Codable {
    struct Input: Codable {
        var language: String
        var application: String
    }
    struct Result: Codable {
        var errorType: String
        var summary: String
        var confidence: Int
    }
    var version: Int
    var createdAt: String
    var input: Input
    var result: Result
}

struct AiRequest {
    var system: String
    var user: String
}

struct AiPayload {
    var system: String
    var user: String
    var redactions: [String: Int]
}
