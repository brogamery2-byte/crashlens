import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Offline, on-device AI that uses Apple's built-in system model (Foundation Models, iOS 26+).
/// No download, no key, and no network. On devices without it, the user can still use a local
/// Ollama / LM Studio / llama.cpp server or a cloud provider.
enum OnDeviceAI {
    static func status() -> (ok: Bool, reason: String?) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return (true, nil)
            case .unavailable(.deviceNotEligible):
                return (false, "This device cannot run the built-in on-device model. Use a local Ollama/LM Studio server or a cloud provider instead.")
            case .unavailable(.appleIntelligenceNotEnabled):
                return (false, "Turn on Apple Intelligence in Settings to use the on-device model. You can also use a local Ollama/LM Studio server or a cloud provider.")
            case .unavailable(.modelNotReady):
                return (false, "The on-device model is still getting ready. Try again in a moment.")
            case .unavailable:
                return (false, "The on-device model is not available on this device right now.")
            @unknown default:
                return (false, "The on-device model is not available on this device right now.")
            }
        }
        #endif
        return (false, "On-device AI needs iOS 26 or later with Apple Intelligence. Update iOS, or use a local Ollama/LM Studio server or a cloud provider.")
    }

    static func ask(system: String, user: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let session = LanguageModelSession(instructions: system)
            do {
                let response = try await session.respond(to: user)
                let answer = splitThinking(response.content).answer
                if answer.isEmpty {
                    throw AIError.message("The on-device model returned an empty answer. Try again.")
                }
                return answer
            } catch let e as AIError {
                throw e
            } catch {
                throw AIError.message("The on-device model failed: \(error.localizedDescription)")
            }
        }
        #endif
        throw AIError.message(status().reason ?? "On-device AI is not available.")
    }
}
