import Foundation
import Security
import UIKit

enum AppTab: Hashable {
    case analyze, history, formats, settings, about
}

struct AppSettings: Codable, Equatable {
    var theme: String = "system"
    var hist: Bool = true
    var full: Bool = false
    var fs: Double = 16
    var wrap: Bool = false
    var ln: Bool = true
    var aiOn: Bool = false
    var aiProvider: ProviderId = .onDevice
    var aiModel: String = ""
    var aiBase: String = ""
    var aiRemember: Bool = false

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        theme = try c.decodeIfPresent(String.self, forKey: .theme) ?? "system"
        hist = try c.decodeIfPresent(Bool.self, forKey: .hist) ?? true
        full = try c.decodeIfPresent(Bool.self, forKey: .full) ?? false
        fs = try c.decodeIfPresent(Double.self, forKey: .fs) ?? 16
        wrap = try c.decodeIfPresent(Bool.self, forKey: .wrap) ?? false
        ln = try c.decodeIfPresent(Bool.self, forKey: .ln) ?? true
        aiOn = try c.decodeIfPresent(Bool.self, forKey: .aiOn) ?? false
        aiProvider = try c.decodeIfPresent(ProviderId.self, forKey: .aiProvider) ?? .onDevice
        aiModel = try c.decodeIfPresent(String.self, forKey: .aiModel) ?? ""
        aiBase = try c.decodeIfPresent(String.self, forKey: .aiBase) ?? ""
        aiRemember = try c.decodeIfPresent(Bool.self, forKey: .aiRemember) ?? false
    }
}

struct Notice: Equatable {
    enum Kind { case info, warn, err }
    var kind: Kind
    var title: String
    var body: String
}

private enum Keychain {
    static let service = "dev.crashlens.app"
    static let account = "ai-api-key"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    static func write(_ value: String) {
        delete()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var tab: AppTab = .analyze
    @Published var settings: AppSettings {
        didSet { if settings != oldValue { saveSettings() } }
    }
    @Published var rawInput: String = ""
    @Published var result: AnalysisResult?
    @Published var notice: Notice?
    @Published var history: [HistoryEntry] = []
    @Published var apiKey: String = ""
    @Published var busy: Bool = false
    @Published var toast: String?
    @Published var heldName: String?
    @Published var heldText: String?
    @Published var heldLines: Int = 0

    private var toastTask: Task<Void, Never>?

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "cl:settings"), let saved = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = saved
        } else {
            settings = AppSettings()
        }
        if let data = defaults.data(forKey: "cl:hist"), let saved = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            history = saved
        }
        apiKey = settings.aiRemember ? Keychain.read() : ""
    }

    // MARK: Persistence

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: "cl:settings")
        }
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: "cl:hist")
        }
    }

    // MARK: Toast and copy

    func showToast(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if Task.isCancelled { return }
            await MainActor.run { self?.toast = nil }
        }
    }

    func copy(_ text: String) {
        UIPasteboard.general.string = text
        showToast("Copied")
    }

    func copyJSON() {
        guard let r = result else { return }
        let formatter = ISO8601DateFormatter()
        let report = ExportReport(
            version: 1,
            createdAt: formatter.string(from: Date()),
            input: ExportReport.Input(language: r.language.rawValue, application: r.platform),
            result: ExportReport.Result(errorType: r.errorType, summary: r.summary, confidence: r.conf.score)
        )
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        if let data = try? enc.encode(report), let text = String(data: data, encoding: .utf8) {
            copy(text)
        }
    }

    // MARK: Input handling

    private static func countLines(_ text: String) -> Int {
        text.utf8.reduce(1) { $0 + ($1 == 10 ? 1 : 0) }
    }

    func loadText(_ text: String, name: String? = nil, fromFile: Bool = false) {
        result = nil
        if text.count > 1_000_000 {
            heldName = name ?? "Log"
            heldText = text
            heldLines = AppModel.countLines(text)
            rawInput = ""
            notice = Notice(kind: .info, title: "Large log loaded", body: "The whole file will be scanned. Press Analyze.")
        } else {
            heldName = nil
            heldText = nil
            heldLines = 0
            rawInput = text
            if fromFile {
                notice = Notice(kind: .info, title: "Loaded", body: "File loaded as text. It is never executed.")
            }
        }
    }

    func loadExample(_ name: String, _ text: String) {
        heldName = nil
        heldText = nil
        heldLines = 0
        result = nil
        rawInput = text
        notice = Notice(kind: .info, title: "Example loaded", body: "Press Analyze to run it.")
    }

    func pasteFromClipboard() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            notice = Notice(kind: .warn, title: "Paste blocked", body: "The clipboard has no text. Copy a log first.")
            return
        }
        loadText(text)
        notice = Notice(kind: .info, title: "Pasted", body: "Press Analyze to run it.")
    }

    func loadFile(_ url: URL) {
        let name = url.lastPathComponent
        let ext = url.pathExtension.lowercased()
        let blocked: Set<String> = ["exe", "dll", "so", "png", "jpg", "jpeg", "gif", "zip", "jar", "class", "pdf", "bin"]
        if blocked.contains(ext) {
            notice = Notice(kind: .err, title: "Unsupported file", body: "CrashLens only reads text files such as .txt, .log, .crash, .md, .json and .xml.")
            return
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if size > 25_000_000 {
                notice = Notice(kind: .err, title: "File too large", body: "CrashLens accepts text files up to 25 MB.")
                return
            }
            let data = try Data(contentsOf: url)
            if data.count > 25_000_000 {
                notice = Notice(kind: .err, title: "File too large", body: "CrashLens accepts text files up to 25 MB.")
                return
            }
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                notice = Notice(kind: .err, title: "Unsupported file", body: "CrashLens could not read this file as text.")
                return
            }
            if String(text.prefix(2000)).contains("\u{0000}") {
                notice = Notice(kind: .err, title: "Unsupported file", body: "This looks like a binary file. Upload a text log instead.")
                return
            }
            loadText(text, name: name, fromFile: true)
        } catch {
            notice = Notice(kind: .err, title: "Could not open the file", body: error.localizedDescription)
        }
    }

    func clearInput() {
        rawInput = ""
        heldName = nil
        heldText = nil
        heldLines = 0
        result = nil
        notice = nil
    }

    func editInput() {
        result = nil
    }

    // MARK: Analysis

    func runAnalysis() {
        let text = heldText ?? rawInput
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            notice = Notice(kind: .info, title: "Nothing to analyze yet", body: "Paste an error, upload a log file, or try one of the examples.")
            return
        }
        busy = true
        notice = Notice(kind: .info, title: "Analyzing…", body: heldText != nil ? "Scanning the whole file." : "")
        let wasLarge = heldText != nil
        Task {
            let reduced = await Task.detached(priority: .userInitiated) { reduceLog(text) }.value
            let found = await Task.detached(priority: .userInitiated) { analyze(reduced.text) }.value
            await MainActor.run {
                self.busy = false
                guard var r = found else {
                    self.notice = Notice(kind: .warn, title: "No recognizable error found", body: "CrashLens found no exception, stack trace or known error pattern. Include the full output around the failure, including lines that start with \"Caused by\" or \"Traceback\".")
                    return
                }
                r.lines = normalizeLog(text).components(separatedBy: "\n")
                self.result = r
                if !wasLarge { self.rawInput = text }
                self.notice = nil
                self.saveHistory(r, raw: text)
            }
        }
    }

    private func saveHistory(_ r: AnalysisResult, raw: String) {
        guard settings.hist else { return }
        let id = UUID().uuidString
        let entry = HistoryEntry(
            id: id,
            ts: Date().timeIntervalSince1970 * 1000,
            title: r.title,
            language: r.language.rawValue,
            application: r.platform,
            errorType: r.errorType,
            summary: r.summary,
            confidence: r.conf.score,
            log: settings.full ? String(raw.prefix(200_000)) : nil
        )
        history.insert(entry, at: 0)
        if history.count > 100 { history = Array(history.prefix(100)) }
        saveHistory()
    }

    func reopen(_ entry: HistoryEntry) {
        if let log = entry.log {
            heldName = nil
            heldText = nil
            heldLines = 0
            rawInput = log
            result = analyze(log)
            notice = nil
        } else {
            heldName = nil
            heldText = nil
            heldLines = 0
            rawInput = ""
            result = nil
            notice = Notice(kind: .info, title: "Full log not stored", body: "Only a summary was saved. Paste or upload the log again to re-open the full analysis.")
        }
        tab = .analyze
    }

    func renameHistory(_ id: String, _ title: String) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, let i = history.firstIndex(where: { $0.id == id }) else { return }
        history[i].title = t
        saveHistory()
    }

    func deleteHistory(_ id: String) {
        history.removeAll { $0.id == id }
        saveHistory()
    }

    func clearHistory() {
        history = []
        saveHistory()
    }

    // MARK: AI

    var aiConfig: AiConfig {
        AiConfig(provider: settings.aiProvider, model: settings.aiModel, apiKey: apiKey, baseUrl: settings.aiBase)
    }

    func setAPIKey(_ value: String) {
        apiKey = value
        if settings.aiRemember { Keychain.write(value) }
    }

    func setRememberKey(_ remember: Bool) {
        settings.aiRemember = remember
        if remember {
            Keychain.write(apiKey)
        } else {
            Keychain.delete()
        }
    }

    func forgetKey() {
        apiKey = ""
        Keychain.delete()
    }

    func runAI(_ req: AiRequest) async throws -> String {
        if settings.aiProvider == .onDevice {
            return try await OnDeviceAI.ask(system: req.system, user: req.user)
        }
        return try await askAi(aiConfig, req)
    }
}
