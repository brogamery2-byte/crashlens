import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Offline AI that runs on this device. It uses Apple's built-in system model (Foundation Models, iOS 26+,
/// with Apple Intelligence) when available. On other phones and tablets it uses a downloaded small
/// language model that runs with llama.cpp when one is installed. Without a downloaded model it uses
/// CrashLens's built-in offline model, which needs no download, no key, no network and no Apple Intelligence.
/// The user can also use a local Ollama / LM Studio / llama.cpp server or a cloud provider.
enum OnDeviceAI {
    /// True when Apple's system model is usable on this device.
    static var appleModelAvailable: Bool { appleStatus().ok }

    /// Status of Apple's system model only.
    static func appleStatus() -> (ok: Bool, reason: String?) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return (true, nil)
            case .unavailable(.deviceNotEligible):
                return (false, "This device cannot run Apple's built-in model.")
            case .unavailable(.appleIntelligenceNotEnabled):
                return (false, "Apple Intelligence is turned off in Settings.")
            case .unavailable(.modelNotReady):
                return (false, "Apple's built-in model is still getting ready.")
            case .unavailable:
                return (false, "Apple's built-in model is not available right now.")
            @unknown default:
                return (false, "Apple's built-in model is not available right now.")
            }
        }
        #endif
        return (false, "This device needs iOS 26 or later with Apple Intelligence to run Apple's model.")
    }

    /// The on-device provider always works: it falls back to the built-in offline model.
    static func status() -> (ok: Bool, reason: String?) {
        (true, nil)
    }

    /// Short description shown in the app for what will answer.
    static func modelLabel() -> String {
        if appleModelAvailable { return "Apple's built-in language model" }
        if let model = LocalModelStore.activeModel() { return "Local model: \(model.name) (llama.cpp)" }
        return BuiltInOfflineModel.label
    }

    static func ask(system: String, user: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let s = appleStatus()
            if s.ok {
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
        }
        #endif
        if let url = LocalModelStore.readyURL(), let model = LocalModelStore.activeModel() {
            do {
                return try await LocalLLM.ask(system: system, user: user, modelURL: url)
            } catch {
                var fallback = BuiltInOfflineModel.ask(system: system, user: user)
                fallback += "\n\nNote: the downloaded local model (\(model.name)) failed: \(error.localizedDescription)\nThis answer comes from the built-in offline model."
                return fallback
            }
        }
        let answer = BuiltInOfflineModel.ask(system: system, user: user)
        if answer.isEmpty {
            throw AIError.message("The offline model returned an empty answer. Try again.")
        }
        return answer
    }
}
