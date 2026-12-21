import Foundation
import SwiftLlama

/// Runs a small GGUF language model on the phone with llama.cpp. It needs no Apple Intelligence,
/// no network and no key. The model file is downloaded once by LocalModelStore and stays on the device.
enum LocalLLM {
    static let label = "Downloaded local model (llama.cpp)"

    /// Limit kept from the model output. The prompt asks for under 250 words.
    private static let maxCharacters = 1800

    /// Asks the downloaded model. The answer uses the plain text that the system prompt asks for.
    static func ask(system: String, user: String, modelURL: URL) async throws -> String {
        let service = await LocalLLMService.shared.service(for: modelURL)
        let messages = [
            LlamaChatMessage(role: .system, content: system),
            LlamaChatMessage(role: .user, content: user),
        ]
        let sampling = LlamaSamplingConfig(temperature: 0.3, seed: 42, topP: 0.9, topK: 40)
        var raw = ""
        do {
            let stream = try await service.streamCompletion(of: messages, samplingConfig: sampling)
            for try await piece in stream {
                raw += piece
                if raw.count >= maxCharacters { break }
            }
        } catch {
            await service.stopCompletion()
            throw error
        }
        await service.stopCompletion()
        let answer = splitThinking(raw).answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if answer.isEmpty {
            throw AIError.message("The local model returned an empty answer. Try again.")
        }
        return answer
    }

    /// Releases the loaded model from memory (for example after the model file is removed).
    static func unload() async {
        await LocalLLMService.shared.unload()
    }
}

/// Keeps one loaded model per file path, so repeated questions do not reload the weights.
actor LocalLLMService {
    static let shared = LocalLLMService()

    private var service: LlamaService?
    private var loadedPath: String?

    func service(for modelURL: URL) -> LlamaService {
        let path = modelURL.path(percentEncoded: false)
        if let service = service, loadedPath == path {
            return service
        }
        let config = LlamaConfig(batchSize: 512, maxTokenCount: 4096, useGPU: true)
        let fresh = LlamaService(modelUrl: modelURL, config: config)
        service = fresh
        loadedPath = path
        return fresh
    }

    func unload() {
        service = nil
        loadedPath = nil
    }
}
