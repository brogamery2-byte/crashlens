import Foundation
import CryptoKit
import SwiftUI

/// One downloadable or imported local language model file (GGUF format).
struct LocalModelInfo: Identifiable, Equatable, Hashable, Codable {
    let id: String
    let name: String
    let file: String
    let downloadURL: String?
    let size: Int64
    let sha256: String?
    let note: String
}

/// Small real language models that run on the phone with llama.cpp.
/// Both are ungated on Hugging Face and licensed under Apache 2.0.
enum LocalModelCatalog {
    static let models: [LocalModelInfo] = [
        LocalModelInfo(
            id: "smollm2-360m-q4_k_m",
            name: "SmolLM2 360M Instruct",
            file: "SmolLM2-360M-Instruct-Q4_K_M.gguf",
            downloadURL: "https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_K_M.gguf",
            size: 270_590_880,
            sha256: "2fa3f013dcdd7b99f9b237717fa0b12d75bbb89984cc1274be1471a465bac9c2",
            note: "Small and fast. Apache 2.0 license."
        ),
        LocalModelInfo(
            id: "qwen2.5-0.5b-q4_k_m",
            name: "Qwen2.5 0.5B Instruct",
            file: "Qwen2.5-0.5B-Instruct-Q4_K_M.gguf",
            downloadURL: "https://huggingface.co/bartowski/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/Qwen2.5-0.5B-Instruct-Q4_K_M.gguf",
            size: 397_808_192,
            sha256: "6eb923e7d26e9cea28811e1a8e852009b21242fb157b26149d3b188f3a8c8653",
            note: "A bit larger and often writes better answers. Apache 2.0 license."
        ),
    ]
}

/// Downloads, verifies, imports and removes local model files. The files live in Application Support.
final class LocalModelStore: ObservableObject {
    static let shared = LocalModelStore()

    static let activeKey = "cl:localModel"
    static let importedKey = "cl:localImported"

    @Published var installed: [LocalModelInfo] = []
    @Published var activeID: String = ""
    @Published var downloadingID: String?
    @Published var progress: Double = 0
    @Published var statusMessage: String?
    @Published var errorMessage: String?

    private var download: ModelDownload?
    private var downloadTask: Task<Void, Never>?

    // MARK: - Paths and lookup (safe from any thread)

    nonisolated static var modelsDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("LocalModels", isDirectory: true)
    }

    @discardableResult
    nonisolated static func ensureDirectory() -> URL {
        let dir = modelsDirectory
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutable = dir
        try? mutable.setResourceValues(values)
        return dir
    }

    nonisolated static func fileURL(forFile name: String) -> URL {
        modelsDirectory.appendingPathComponent(name)
    }

    nonisolated static func importedModels() -> [LocalModelInfo] {
        let names = UserDefaults.standard.stringArray(forKey: importedKey) ?? []
        return names.prefix(20).map { name in
            let url = fileURL(forFile: name)
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            return LocalModelInfo(
                id: "imported:" + name,
                name: name.replacingOccurrences(of: ".gguf", with: ""),
                file: name,
                downloadURL: nil,
                size: size,
                sha256: nil,
                note: "Imported from Files."
            )
        }
    }

    nonisolated static func allModels() -> [LocalModelInfo] {
        LocalModelCatalog.models + importedModels()
    }

    nonisolated static func isInstalled(_ model: LocalModelInfo) -> Bool {
        let url = fileURL(forFile: model.file)
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]), let size = values.fileSize else { return false }
        return size > 0
    }

    nonisolated static func activeModel() -> LocalModelInfo? {
        let ready = allModels().filter(isInstalled)
        let saved = UserDefaults.standard.string(forKey: activeKey)
        if let saved = saved, let match = ready.first(where: { $0.id == saved }) { return match }
        return ready.first
    }

    nonisolated static func readyURL() -> URL? {
        activeModel().map { fileURL(forFile: $0.file) }
    }

    nonisolated static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let data = try handle.read(upToCount: 1_048_576) ?? Data()
            if data.isEmpty { break }
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Lifecycle

    init() {
        Self.ensureDirectory()
        reload()
        activeID = Self.activeModel()?.id ?? ""
    }

    func reload() {
        installed = Self.allModels().filter(Self.isInstalled)
        if !installed.contains(where: { $0.id == activeID }) {
            activeID = Self.activeModel()?.id ?? ""
        }
    }

    func use(_ model: LocalModelInfo) {
        guard Self.isInstalled(model) else { return }
        if activeID != model.id {
            Task { await LocalLLM.unload() }
        }
        activeID = model.id
        UserDefaults.standard.set(model.id, forKey: Self.activeKey)
    }

    // MARK: - Download

    func download(_ model: LocalModelInfo) {
        guard downloadingID == nil else { return }
        guard let urlString = model.downloadURL, let url = URL(string: urlString) else { return }
        Self.ensureDirectory()
        errorMessage = nil
        statusMessage = nil
        progress = 0
        downloadingID = model.id

        let d = ModelDownload(url: url) { [weak self] value in
            Task { @MainActor in
                guard let self = self, self.downloadingID == model.id else { return }
                self.progress = value
            }
        }
        download = d
        downloadTask = Task { [weak self] in
            guard let self = self else { return }
            do {
                let tmp = try await d.start()
                await MainActor.run {
                    if self.downloadingID == model.id { self.statusMessage = "Checking the file…" }
                }
                let hash = try await Task.detached(priority: .utility) {
                    try LocalModelStore.sha256(of: tmp)
                }.value
                if let expected = model.sha256, hash.lowercased() != expected.lowercased() {
                    try? FileManager.default.removeItem(at: tmp)
                    throw ModelDownloadError.message("The downloaded file is not the expected model file. Check your connection and try again.")
                }
                let dest = LocalModelStore.fileURL(forFile: model.file)
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: tmp, to: dest)
                let accepted = await MainActor.run { () -> Bool in
                    guard self.downloadingID == model.id else { return false }
                    self.downloadingID = nil
                    self.download = nil
                    self.downloadTask = nil
                    self.progress = 1
                    self.statusMessage = nil
                    self.use(model)
                    self.reload()
                    return true
                }
                if !accepted {
                    try? FileManager.default.removeItem(at: dest)
                }
            } catch {
                await MainActor.run {
                    guard self.downloadingID == model.id else { return }
                    self.downloadingID = nil
                    self.download = nil
                    self.downloadTask = nil
                    self.progress = 0
                    self.statusMessage = nil
                    if !isCancellation(error) {
                        self.errorMessage = "Download failed: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    func cancelDownload() {
        download?.cancel()
        downloadTask?.cancel()
        let id = downloadingID
        download = nil
        downloadTask = nil
        downloadingID = nil
        progress = 0
        statusMessage = nil
        if let id = id, let model = Self.allModels().first(where: { $0.id == id }) {
            try? FileManager.default.removeItem(at: Self.fileURL(forFile: model.file))
        }
    }

    // MARK: - Import and remove

    func importFile(_ url: URL) {
        errorMessage = nil
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let name = url.lastPathComponent
        guard name.lowercased().hasSuffix(".gguf") else {
            errorMessage = "Choose a .gguf model file."
            return
        }
        let dest = Self.fileURL(forFile: name)
        do {
            Self.ensureDirectory()
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: url, to: dest)
            var names = UserDefaults.standard.stringArray(forKey: Self.importedKey) ?? []
            if !names.contains(name) {
                names.append(name)
                UserDefaults.standard.set(names, forKey: Self.importedKey)
            }
            if let model = Self.allModels().first(where: { $0.file == name }) {
                use(model)
            }
            // Drop any loaded weights so the next question reads the imported file.
            Task { await LocalLLM.unload() }
            reload()
        } catch {
            errorMessage = "Could not import the file: \(error.localizedDescription)"
        }
    }

    func remove(_ model: LocalModelInfo) {
        try? FileManager.default.removeItem(at: Self.fileURL(forFile: model.file))
        if model.id.hasPrefix("imported:") {
            var names = UserDefaults.standard.stringArray(forKey: Self.importedKey) ?? []
            names.removeAll { $0 == model.file }
            UserDefaults.standard.set(names, forKey: Self.importedKey)
        }
        if activeID == model.id {
            activeID = ""
            UserDefaults.standard.removeObject(forKey: Self.activeKey)
        }
        Task { await LocalLLM.unload() }
        reload()
    }
}

// MARK: - Download helper

private enum ModelDownloadError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let m): return m
        }
    }
}

private func isCancellation(_ error: Error) -> Bool {
    if error is CancellationError { return true }
    if let urlError = error as? URLError, urlError.code == .cancelled { return true }
    return false
}

/// URLSession download that reports progress and returns a temporary file URL.
private final class ModelDownload: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let url: URL
    private let onProgress: @Sendable (Double) -> Void
    private let lock = NSLock()
    private var continuation: CheckedContinuation<URL, Error>?
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var finished = false
    private var cancelled = false
    private var lastReported = -1.0

    init(url: URL, onProgress: @escaping @Sendable (Double) -> Void) {
        self.url = url
        self.onProgress = onProgress
    }

    func start() async throws -> URL {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<URL, Error>) in
                lock.lock()
                if cancelled {
                    lock.unlock()
                    cont.resume(throwing: CancellationError())
                    return
                }
                continuation = cont
                let config = URLSessionConfiguration.ephemeral
                config.timeoutIntervalForRequest = 60
                config.timeoutIntervalForResource = 3600
                let s = URLSession(configuration: config, delegate: self, delegateQueue: nil)
                let t = s.downloadTask(with: URLRequest(url: url))
                session = s
                task = t
                lock.unlock()
                t.resume()
            }
        } onCancel: {
            self.cancel()
        }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let t = task
        lock.unlock()
        t?.cancel()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let value = min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        lock.lock()
        let report = value - lastReported >= 0.002 || value >= 1.0
        if report { lastReported = value }
        lock.unlock()
        if report { onProgress(value) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("crashlens-model-\(UUID().uuidString).gguf")
        do {
            try? FileManager.default.removeItem(at: tmp)
            try FileManager.default.moveItem(at: location, to: tmp)
            finish(.success(tmp))
        } catch {
            finish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            finish(.failure(error))
        }
    }

    private func finish(_ result: Result<URL, Error>) {
        lock.lock()
        if finished {
            lock.unlock()
            return
        }
        finished = true
        let cont = continuation
        continuation = nil
        let s = session
        session = nil
        lock.unlock()
        s?.finishTasksAndInvalidate()
        cont?.resume(with: result)
    }
}
