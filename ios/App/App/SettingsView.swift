import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var localModels = LocalModelStore.shared
    @State private var showModelImporter = false
    @State private var testStatus = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    appearanceCard
                    analysisCard
                    privacyCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .navigationTitle("Settings")
        }
    }

    private var appearanceCard: some View {
        GlassCard("Appearance") {
            Picker("Theme", selection: $model.settings.theme) {
                Text("System").tag("system")
                Text("Dark").tag("dark")
                Text("Light").tag("light")
            }
            .pickerStyle(.segmented)

            HStack(spacing: 10) {
                Text("Font size").font(.footnote).foregroundStyle(.secondary)
                Slider(value: $model.settings.fs, in: 13...20, step: 1)
                Text("\(Int(model.settings.fs))")
                    .font(.footnote.monospacedDigit())
                    .frame(width: 24, alignment: .trailing)
            }

            Toggle("Wrap lines in the log viewer", isOn: $model.settings.wrap)
                .font(.footnote)
        }
    }

    private var analysisCard: some View {
        GlassCard("Analysis") {
            Text("The rule-based analysis always runs first, locally.")
                .font(.footnote).foregroundStyle(.secondary)
            Toggle(isOn: $model.settings.aiOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("AI second opinion (offline or online)").font(.subheadline)
                    Text(model.settings.aiOn
                         ? "ON: an Ask AI button appears on results. Choose the on-device model (works offline on every device), a local Ollama/LM Studio server, or a cloud provider. Nothing is sent until you review a preview and press Send."
                         : "OFF (default). Nothing is ever sent anywhere.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if model.settings.aiOn {
                Divider()
                aiPanel
            }
        }
    }

    @ViewBuilder private var aiPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Provider", selection: $model.settings.aiProvider) {
                ForEach(ProviderId.allCases) { p in
                    Text(p.label).tag(p)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)

            if model.settings.aiProvider == .onDevice {
                onDevicePanel
            } else {
                cloudPanel
            }
        }
    }

    @ViewBuilder private var onDevicePanel: some View {
        let apple = OnDeviceAI.appleStatus()
        Text("Runs offline on this device. No key, no account, and nothing leaves the device. On iOS 26 or later with Apple Intelligence, Apple's built-in language model writes the answer. On other phones and tablets you can download a small real language model that runs with llama.cpp. Without a downloaded model, CrashLens uses its built-in offline model, which explains the rule-based findings and needs no download.")
            .font(.footnote).foregroundStyle(.secondary)
        if apple.ok {
            Label("Apple's built-in model is ready. It works with no network.", systemImage: "checkmark.seal.fill")
                .font(.footnote)
                .foregroundStyle(Palette.green)
        } else {
            Text("\(apple.reason ?? "Apple's built-in model is not available.")")
                .font(.caption).foregroundStyle(.secondary)
        }
        localModelPanel
    }

    @ViewBuilder private var localModelPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Text("Local language model (llama.cpp)").font(.subheadline.weight(.semibold))
            if OnDeviceAI.appleModelAvailable {
                Text("Apple's built-in model is used first. You can still download a local model as a backup.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let active = LocalModelStore.activeModel() {
                Label("Ready: \(active.name). Offline answers come from this model.", systemImage: "checkmark.seal.fill")
                    .font(.footnote)
                    .foregroundStyle(Palette.green)
            } else {
                Text("No local model downloaded yet. Answers use the built-in offline model (rule-based text).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(LocalModelCatalog.models + LocalModelStore.importedModels().filter(LocalModelStore.isInstalled)) { item in
                modelRow(item)
            }
            HStack(spacing: 8) {
                Button {
                    showModelImporter = true
                } label: {
                    Label("Import GGUF file", systemImage: "folder")
                }
                .buttonStyle(LiquidButtonStyle())
            }
            if let err = localModels.errorMessage {
                Text("✕ \(err)").font(.caption).foregroundStyle(Palette.red)
            }
            Text("The model file is downloaded once over HTTPS from Hugging Face and checked with SHA-256. After that, answers work with no network. CrashLens only reads the file. The models are Apache 2.0 licensed. A 360M–0.5B parameter model is small: it writes more natural text than the built-in rules, but it can be slow on older phones and it can be wrong. If a question is too long or the model fails, CrashLens falls back to the built-in offline model.")
                .font(.caption).foregroundStyle(.secondary)
            Text("Tip: you can also use a local Ollama, LM Studio or llama.cpp server on your computer with the OpenAI-compatible provider below.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .fileImporter(isPresented: $showModelImporter, allowedContentTypes: [UTType(filenameExtension: "gguf") ?? .data], allowsMultipleSelection: false) { outcome in
            switch outcome {
            case .success(let urls):
                if let url = urls.first { localModels.importFile(url) }
            case .failure(let error):
                localModels.errorMessage = "Could not open the file: \(error.localizedDescription)"
            }
        }
    }

    private func modelRow(_ item: LocalModelInfo) -> some View {
        let installed = LocalModelStore.isInstalled(item)
        let isActive = localModels.activeID == item.id
        let isDownloading = localModels.downloadingID == item.id
        let sizeText = ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file)
        return VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.footnote.weight(.semibold))
                Text("\(sizeText) · \(item.note)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if isDownloading {
                ProgressView(value: localModels.progress)
                    .tint(Palette.accent)
                HStack(spacing: 8) {
                    Text("\(Int(localModels.progress * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    if let msg = localModels.statusMessage, !msg.isEmpty {
                        Text(msg).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Cancel") { localModels.cancelDownload() }
                        .buttonStyle(LiquidButtonStyle())
                }
            } else if installed {
                HStack(spacing: 8) {
                    if isActive {
                        Label("In use", systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Palette.green)
                    } else {
                        Button("Use this model") { localModels.use(item) }
                            .buttonStyle(LiquidButtonStyle())
                    }
                    Spacer()
                    Button("Remove") { localModels.remove(item) }
                        .buttonStyle(LiquidButtonStyle())
                }
            } else if item.downloadURL != nil {
                Button {
                    localModels.download(item)
                } label: {
                    Label("Download (\(sizeText))", systemImage: "arrow.down.circle")
                }
                .buttonStyle(LiquidButtonStyle())
                .disabled(localModels.downloadingID != nil)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder private var cloudPanel: some View {
        Text("Pick a provider and use your own API key. When you press Send on a preview, that excerpt goes directly from this device to the provider. CrashLens has no server and never sees your key or log. Usage is billed to your account with the provider.")
            .font(.footnote).foregroundStyle(.secondary)

        VStack(alignment: .leading, spacing: 4) {
            Text("Model").font(.caption).foregroundStyle(.secondary)
            TextField("Model name from your provider docs", text: $model.settings.aiModel)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .font(.system(.subheadline, design: .monospaced))
                .padding(10)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }

        if model.settings.aiProvider == .openAICompatible {
            VStack(alignment: .leading, spacing: 6) {
                Text("Base URL").font(.caption).foregroundStyle(.secondary)
                TextField("https://api.openai.com/v1", text: $model.settings.aiBase)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .keyboardType(.URL)
                    .font(.system(.subheadline, design: .monospaced))
                    .padding(10)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(BASE_URL_PRESETS.enumerated()), id: \.offset) { _, preset in
                            Button {
                                model.settings.aiBase = preset.url
                            } label: {
                                Text(preset.name).font(.caption.weight(.medium))
                            }
                            .buttonStyle(LiquidButtonStyle())
                        }
                    }
                }
                Text("For an offline model server on your computer or local network: run Ollama, LM Studio or llama.cpp and use its base URL. Leave the key empty. On a phone, localhost means the phone itself, so use the computer's local IP address instead (for example http://192.168.1.20:11434/v1).")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }

        VStack(alignment: .leading, spacing: 4) {
            Text("API key").font(.caption).foregroundStyle(.secondary)
            SecureField("API key", text: Binding(
                get: { model.apiKey },
                set: { model.setAPIKey($0) }
            ))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .font(.system(.subheadline, design: .monospaced))
            .padding(10)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }

        Toggle(isOn: Binding(
            get: { model.settings.aiRemember },
            set: { model.setRememberKey($0) }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Remember the key on this device").font(.subheadline)
                Text("Off by default: the key is kept in memory and disappears when you close the app. If on, it is stored in the iOS Keychain on this device.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }

        HStack(spacing: 8) {
            Button {
                testConnection()
            } label: {
                Label("Test connection", systemImage: "antenna.radiowaves.left.and.right")
            }
            .buttonStyle(LiquidButtonStyle())
            Button {
                model.forgetKey()
                testStatus = "Key forgotten."
            } label: {
                Label("Forget key", systemImage: "key.slash")
            }
            .buttonStyle(LiquidButtonStyle())
        }
        if !testStatus.isEmpty {
            Text(testStatus).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func testConnection() {
        let problem = validateConfig(model.aiConfig)
        if let problem = problem {
            testStatus = "✕ \(problem)"
            return
        }
        testStatus = "Testing…"
        Task { @MainActor in
            do {
                let reply = try await model.runAI(AiRequest(system: "You are a connectivity test.", user: "Reply with the single word OK."))
                testStatus = "✓ Connected. The provider replied: \(String(reply.prefix(80)))"
            } catch {
                testStatus = "✕ \(error.localizedDescription)"
            }
        }
    }

    private var privacyCard: some View {
        GlassCard("Privacy") {
            Toggle(isOn: $model.settings.hist) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Store history").font(.subheadline)
                    Text("Save a summary of each analysis on this device.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $model.settings.full) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Store full logs with history").font(.subheadline)
                    Text("Saves up to 200 KB of each log on this device so you can reopen analyses. Logs may contain private paths or usernames.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Supported formats

private let FORMATS: [(name: String, errors: String, parsing: String, limits: String)] = [
    ("Java",
     "Exception, RuntimeException, NullPointerException, ClassNotFoundException, NoClassDefFoundError, OutOfMemoryError, StackOverflowError, UnsupportedClassVersionError, IllegalArgumentException, IllegalStateException, UnsupportedOperationException, ArrayIndexOutOfBoundsException, ClassCastException.",
     "Parses \"at pkg.Class.method(File.java:12)\" frames and Caused by chains.",
     "Messages are matched by text; no bytecode or classpath inspection."),
    ("Python",
     "Traceback, ModuleNotFoundError, KeyError, ImportError, IndexError, AttributeError, FileNotFoundError, ValueError, TypeError, ZeroDivisionError, PermissionError, MemoryError, RecursionError, ConnectionError/TimeoutError, json JSONDecodeError, plus generic handling of other *Error names.",
     "Parses File \"x.py\", line N, in fn frames.",
     "Only the listed errors have dedicated rules."),
    ("JavaScript / TypeScript / Node.js",
     "TypeError (undefined/null property), ReferenceError, SyntaxError, invalid JSON, maximum call stack, unhandled promise rejections, module resolution, ESM/CommonJS conflicts, npm ERESOLVE and EACCES, TypeScript compiler errors (TSxxxx), ENOENT file not found, EADDRINUSE port in use, ECONNREFUSED, CORS blocks, failed fetch, \"X is not a function\".",
     "Parses \"at fn (file:line:col)\" frames.",
     "No source map support. Other npm errors get only a generic explanation."),
    ("C / C++",
     "Undefined reference (linker), missing headers, undeclared identifiers and similar compile errors, segmentation fault.",
     "No frame parser.",
     "Only a few common compiler errors have dedicated rules."),
    ("Git",
     "Push rejected (non-fast-forward), authentication failures, merge conflicts, detached HEAD, not a git repository, branch without upstream.",
     "Text matching only.",
     "No dedicated rules for other remote or rebase errors."),
    ("Swift / iOS",
     "Uncaught Objective-C and Swift exceptions (NSInvalidArgumentException and others), Swift fatal errors (index out of range, unexpected nil), EXC_BAD_ACCESS, EXC_BREAKPOINT and SIGABRT crash lines.",
     "Text matching plus crash keyword classification. App crash reports from the device work.",
     "This is not a symbolicator: addresses are not turned into function names. Use Xcode for full crash reports."),
    ("Minecraft",
     "Crash reports and logs for Fabric, Forge, NeoForge, Quilt, Paper, Spigot, Bukkit: LWJGL failures, Mixin failures, missing dependencies, Java version mismatch, Forge/NeoForge mod loading errors, OpenGL/GLFW failures, Paper/Spigot plugin load failures.",
     "Extracts Minecraft/loader/Java versions, OS, mod list (Fabric crash report format), suspected mod from mixin config names and stack packages.",
     "Mod list extraction is tuned to the Fabric crash report layout. A suspected mod is a hint, not proof."),
    ("Generic logs",
     "Any text containing an exception-style line or stack frames.",
     "The whole log (up to 25 MB) is scanned and shown in a log viewer.",
     "Logs with no recognizable error show a \"no recognizable error\" message."),
]

struct FormatsView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Text("What CrashLens understands today. Anything not listed here is not claimed.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Array(FORMATS.enumerated()), id: \.offset) { _, f in
                        GlassCard {
                            DisclosureGroup {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Errors: \(f.errors)").font(.footnote)
                                    Text("Parsing: \(f.parsing)").font(.footnote)
                                    Text("Limits: \(f.limits)").font(.footnote).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 8)
                            } label: {
                                Text(f.name).font(.subheadline.weight(.semibold))
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .navigationTitle("Supported formats")
        }
    }
}

// MARK: - About

struct AboutView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass.circle.fill")
                            .font(.system(size: 54))
                            .foregroundStyle(Palette.accent)
                            .symbolRenderingMode(.hierarchical)
                        Text("CrashLens").font(.title2.weight(.bold))
                        Text("Turn scary errors into understandable answers.")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 6)

                    GlassCard("About") {
                        Text("CrashLens is an open-source developer tool designed to make technical errors easier to understand. It analyzes logs locally using deterministic parsers and pattern matching, with an optional AI second opinion that can run fully offline on this device or on a local model server.")
                            .font(.footnote)
                    }

                    GlassCard("Privacy") {
                        Text("Your logs are processed locally on this device. Nothing is sent anywhere unless you turn on AI second opinion in Settings and press Send on a preview. Then only the excerpt you reviewed goes directly from your device to the model or provider you chose. The on-device model needs no network at all. Uploaded files are read as text only and never executed. Log content is shown as plain text, never as HTML.")
                            .font(.footnote)
                    }

                    GlassCard("Not built yet") {
                        Text("A CLI, a GitHub Action, and importing or exporting analysis files are not built yet.")
                            .font(.footnote)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .navigationTitle("About")
        }
    }
}
