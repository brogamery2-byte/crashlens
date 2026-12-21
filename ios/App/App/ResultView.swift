import SwiftUI

struct ResultView: View {
    @EnvironmentObject var model: AppModel
    let result: AnalysisResult
    @State private var targetLine: Int?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    topBar
                    summaryCard
                    whatHappened
                    whyItHappened
                    if result.env.mc { minecraftCard }
                    evidenceCard(proxy: proxy)
                    fixesCard
                    AISectionView(result: result)
                    environmentCard
                    stackCard
                    originalLogCard
                        .id("original-log")
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                model.editInput()
            } label: {
                Label("Edit input", systemImage: "chevron.left")
            }
            .buttonStyle(LiquidButtonStyle())
            Spacer()
            Button {
                model.copyJSON()
            } label: {
                Label("Copy as JSON", systemImage: "doc.on.doc")
            }
            .buttonStyle(LiquidButtonStyle())
        }
    }

    private var summaryCard: some View {
        GlassCard {
            Text([result.language.rawValue, result.platform != result.language.rawValue ? result.platform : nil, "Error"]
                .compactMap { $0 }.joined(separator: " • "))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(result.title)
                .font(.system(.title3, design: .monospaced).weight(.semibold))
                .textSelection(.enabled)
            Text(result.summary)
                .font(.subheadline)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Confidence: \(result.conf.score)%").font(.footnote.weight(.semibold))
                    Spacer()
                }
                ProgressView(value: Double(result.conf.score), total: 100)
                    .tint(Palette.green)
                ForEach(result.conf.items, id: \.label) { item in
                    HStack(spacing: 6) {
                        Image(systemName: item.ok ? "checkmark.circle.fill" : "xmark.circle")
                            .font(.caption)
                            .foregroundStyle(item.ok ? Palette.green : Color.secondary)
                        Text("\(item.label) (+\(item.points))")
                            .font(.caption)
                            .foregroundStyle(item.ok ? Color.primary : Color.secondary)
                    }
                }
            }
        }
    }

    private var whatHappened: some View {
        GlassCard("What happened") {
            Text(result.summary).font(.subheadline)
            if let exc = result.exc {
                Text(exc.msg.isEmpty ? exc.name : "\(exc.name): \(exc.msg)")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
    }

    private var whyItHappened: some View {
        GlassCard("Why it happened") {
            Text(result.why).font(.subheadline)
            if result.pattern == "generic" {
                Text("Confidence is lower because no specific rule matched.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let doc = result.doc, let url = URL(string: doc) {
                Link(destination: url) {
                    Label("Learn more (official docs)", systemImage: "arrow.up.right.square")
                        .font(.footnote.weight(.medium))
                }
            }
        }
    }

    private var minecraftCard: some View {
        GlassCard("Minecraft") {
            let env = result.env
            let loader = [env.loader, env.loaderVer].compactMap { $0 }.joined(separator: " ")
            let os = [env.os, env.arch].compactMap { $0 }.joined(separator: " ")
            if let v = env.mcVer { InfoRow(key: "Minecraft", value: v) }
            if !loader.isEmpty { InfoRow(key: "Loader", value: loader) }
            if let v = env.java { InfoRow(key: "Java", value: v) }
            if !os.isEmpty { InfoRow(key: "OS", value: os) }
            if env.mixins > 0 { InfoRow(key: "Mixin errors", value: "\(env.mixins)") }
            if !env.mods.isEmpty { InfoRow(key: "Mods detected", value: "\(env.mods.count)") }
            if let sus = result.sus {
                InfoRow(key: "Suspected mod", value: "\(sus.id)\(sus.version.map { " " + $0 } ?? "") (from \(sus.via))")
            }
            if result.sus != nil {
                Text("This is a suspicion, not proof: the mod appears in the failing code path, but another mod or version mismatch could be the real cause.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if !env.mods.isEmpty {
                DisclosureGroup("Mods (\(env.mods.count))") {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(env.mods.prefix(60).enumerated()), id: \.offset) { _, m in
                            Text("\(m.id) \(m.version)")
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                }
                .font(.footnote.weight(.medium))
            }
        }
    }

    private func evidenceCard(proxy: ScrollViewProxy) -> some View {
        GlassCard("Evidence") {
            Text("Lines from your log that support this conclusion.")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach(result.evidence, id: \.self) { e in
                VStack(alignment: .leading, spacing: 6) {
                    Text("Line \(e.n)").font(.caption).foregroundStyle(.secondary)
                    Text(e.t)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Palette.amber.opacity(0.13), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Button {
                        targetLine = e.n
                        withAnimation { proxy.scrollTo("original-log", anchor: .top) }
                    } label: {
                        Label("Show in original log", systemImage: "arrow.down.to.line")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(LiquidButtonStyle())
                }
                .padding(.bottom, 4)
            }
        }
    }

    private var fixesCard: some View {
        GlassCard("Suggested fixes") {
            ForEach(Array(result.fixes.enumerated()), id: \.offset) { index, fix in
                VStack(alignment: .leading, spacing: 7) {
                    if index > 0 { Divider() }
                    Text(fix.t).font(.subheadline.weight(.semibold))
                    HStack(spacing: 6) {
                        Tag(text: "Difficulty: \(fix.d)")
                        Tag(text: "Risk: \(fix.r)")
                    }
                    Text(fix.w).font(.subheadline)
                    if let cmd = fix.c {
                        HStack(spacing: 8) {
                            Text(cmd)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                model.copy(cmd)
                            } label: {
                                Image(systemName: "doc.on.doc")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Copy command")
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(.vertical, 2)
            }
            if !result.avoid.isEmpty {
                Divider()
                Text("What not to do").font(.subheadline.weight(.semibold))
                ForEach(result.avoid, id: \.self) { a in
                    HStack(alignment: .top, spacing: 6) {
                        Text("•")
                        Text(a)
                    }
                    .font(.footnote)
                }
            }
            Text("Commands are shown for you to review and copy. CrashLens never runs anything.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var environmentCard: some View {
        GlassCard("Environment") {
            InfoRow(key: "Language", value: result.language.rawValue)
            InfoRow(key: "Platform", value: result.platform)
            InfoRow(key: "Error type", value: result.errorType)
            InfoRow(key: "Severity", value: "Error")
            if !result.env.mc, let java = result.env.java { InfoRow(key: "Java", value: java) }
            if result.env.node { InfoRow(key: "Node.js tooling", value: "yes") }
        }
    }

    private var stackCard: some View {
        GlassCard("Stack trace (\(result.frameCount) frames)") {
            if result.frames.isEmpty {
                Text("No stack frames were found in this input.")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(result.frames.prefix(40).enumerated()), id: \.offset) { _, f in
                        Text(frameText(f))
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private func frameText(_ f: StackFrame) -> String {
        let cls = f.className.map { "\($0)." } ?? ""
        let fn = f.function ?? "(anonymous)"
        var loc = f.file ?? ""
        if let line = f.line { loc += ":\(line)" }
        if let column = f.column { loc += ":\(column)" }
        return "\(cls)\(fn)  \(loc)"
    }

    private var originalLogCard: some View {
        GlassCard("Original log") {
            Text("All \(result.lines.count.formatted()) lines were scanned.")
                .font(.footnote).foregroundStyle(.secondary)
            LogViewer(
                lines: result.lines,
                evidenceLines: Set(result.evidence.map { $0.n }),
                targetLine: $targetLine
            )
        }
    }
}

// MARK: - Log viewer

struct LogViewer: View {
    @EnvironmentObject var model: AppModel
    let lines: [String]
    let evidenceLines: Set<Int>
    @Binding var targetLine: Int?

    @State private var query = ""
    @State private var jumpText = ""
    @State private var hits: [Int] = []
    @State private var hitIndex = -1
    @State private var highlight: Int?

    private let maxShown = 5000

    private var shown: [String] {
        lines.count > maxShown ? Array(lines.prefix(maxShown)) : lines
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.caption).foregroundStyle(.secondary)
                    TextField("Search log", text: $query)
                        .font(.footnote)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button {
                    go(delta: -1)
                } label: {
                    Image(systemName: "chevron.up")
                }
                .buttonStyle(.borderless)
                Button {
                    go(delta: 1)
                } label: {
                    Image(systemName: "chevron.down")
                }
                .buttonStyle(.borderless)
            }

            HStack(spacing: 8) {
                TextField("Jump to line", text: $jumpText)
                    .font(.footnote)
                    .keyboardType(.numberPad)
                    .frame(width: 100)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button {
                    jump()
                } label: {
                    Label("Go", systemImage: "arrow.right")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(LiquidButtonStyle())
                Spacer()
                Toggle("Wrap", isOn: $model.settings.wrap)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .scaleEffect(0.8)
            }

            ScrollViewReader { proxy in
                ScrollView(model.settings.wrap ? .vertical : [.vertical, .horizontal]) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(shown.indices, id: \.self) { i in
                            row(i)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .frame(height: 380)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                .onChange(of: query) { _ in
                    runSearch()
                }
                .onChange(of: targetLine) { value in
                    guard let n = value else { return }
                    scrollToLine(n, proxy: proxy)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        if highlight == n { highlight = nil }
                        if targetLine == n { targetLine = nil }
                    }
                }
                .onChange(of: scrollRequest) { value in
                    guard let n = value else { return }
                    withAnimation { proxy.scrollTo(n, anchor: .center) }
                    scrollRequest = nil
                }
            }

            if lines.count > maxShown {
                Text("Showing the first \(maxShown.formatted()) of \(lines.count.formatted()) lines.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func row(_ i: Int) -> some View {
        let line = shown[i]
        let n = i + 1
        let isHit = !query.isEmpty && line.lowercased().contains(query.lowercased())
        return HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.system(size: max(10, model.settings.fs - 4), design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 42, alignment: .trailing)
                .contentShape(Rectangle())
                .onTapGesture { model.copy(line) }
                .accessibilityLabel("Line \(n). Tap to copy.")
            Text(line.isEmpty ? " " : line)
                .font(.system(size: max(11, model.settings.fs - 3), design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: !model.settings.wrap, vertical: true)
        }
        .padding(.vertical, 2)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(rowBackground(n: n, isHit: isHit))
        .id(n)
    }

    private func rowBackground(n: Int, isHit: Bool) -> Color {
        if highlight == n { return Palette.accent.opacity(0.32) }
        if isHit { return Palette.amber.opacity(0.30) }
        if evidenceLines.contains(n) { return Palette.amber.opacity(0.15) }
        return .clear
    }

    private func runSearch() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        hits = []
        hitIndex = -1
        highlight = nil
        guard !q.isEmpty else { return }
        for (i, line) in shown.enumerated() where line.lowercased().contains(q) {
            hits.append(i + 1)
            if hits.count >= 20_000 { break }
        }
    }

    private func go(delta: Int) {
        guard !hits.isEmpty else {
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { model.showToast("No matches") }
            return
        }
        hitIndex = (hitIndex + delta + hits.count) % hits.count
        let n = hits[hitIndex]
        highlight = n
        scrollRequest = n
        model.showToast("\(hitIndex + 1) / \(hits.count)")
    }

    @State private var scrollRequest: Int?

    private func scrollToLine(_ n: Int, proxy: ScrollViewProxy) {
        guard n >= 1, n <= shown.count else {
            model.showToast("Line not shown")
            return
        }
        highlight = n
        withAnimation { proxy.scrollTo(n, anchor: .center) }
    }

    private func jump() {
        guard let n = Int(jumpText.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
        if n < 1 || n > lines.count {
            model.showToast("No such line")
            return
        }
        if n > shown.count {
            model.showToast("Line not shown")
            return
        }
        highlight = n
        scrollRequest = n
    }
}

// MARK: - AI second opinion

struct AISectionView: View {
    @EnvironmentObject var model: AppModel
    let result: AnalysisResult

    private enum Phase {
        case intro
        case preview(AiPayload)
        case loading
        case answer(String)
        case error(String)
    }

    @State private var phase: Phase = .intro

    private var provider: ProviderId { model.settings.aiProvider }
    private var label: String { provider.label }

    var body: some View {
        GlassCard("Second opinion (AI)") {
            if !model.settings.aiOn {
                Text("Turn on AI analysis in Settings to ask your own AI provider or the on-device model to double-check this result. It is off by default, and nothing is sent without a preview.")
                    .font(.footnote).foregroundStyle(.secondary)
                Button {
                    model.tab = .settings
                } label: {
                    Label("Open Settings", systemImage: "gearshape")
                }
                .buttonStyle(LiquidButtonStyle())
            } else if let problem = configProblem {
                Text(problem).font(.footnote).foregroundStyle(.secondary)
                Button {
                    model.tab = .settings
                } label: {
                    Label("Open Settings", systemImage: "gearshape")
                }
                .buttonStyle(LiquidButtonStyle())
            } else {
                content
            }
        }
    }

    private var configProblem: String? {
        if provider == .onDevice {
            let status = OnDeviceAI.status()
            return status.ok ? nil : status.reason
        }
        return validateConfig(model.aiConfig)
    }

    private var introText: String {
        if provider == .onDevice {
            if OnDeviceAI.appleModelAvailable {
                return "Runs Apple's built-in model on this device. No network, no key. Review the excerpt first."
            }
            if let local = LocalModelStore.activeModel() {
                return "Runs the downloaded local model (\(local.name)) on this device with llama.cpp. No network, no key. Review the excerpt first."
            }
            return "Runs CrashLens's built-in offline model on this device. No network, no key, and no Apple Intelligence needed. You can download a small real language model in Settings. Review the excerpt first."
        }
        return "Sends a short, redacted summary to \(label) for a second opinion. You review it first."
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .intro:
            Text(introText).font(.footnote).foregroundStyle(.secondary)
            Button {
                phase = .preview(buildPayload(result))
            } label: {
                Label("Ask \(label) to double-check", systemImage: "sparkles")
            }
            .buttonStyle(LiquidButtonStyle(prominent: true))

        case .preview(let payload):
            Text("Review before sending. Only this excerpt goes to \(label). Your full log stays on this device.")
                .font(.footnote)
            ScrollView {
                Text(payload.user)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(maxHeight: 240)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(describeRedactions(payload.redactions) + " Check the text above for anything private that was not caught.")
                .font(.caption).foregroundStyle(.secondary)
            DisclosureGroup("Instructions sent with it") {
                Text(payload.system)
                    .font(.system(.caption2, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            }
            .font(.footnote.weight(.medium))
            HStack(spacing: 8) {
                Button {
                    send(payload)
                } label: {
                    Label("Send to \(label)", systemImage: "paperplane")
                }
                .buttonStyle(LiquidButtonStyle(prominent: true))
                Button {
                    phase = .intro
                } label: {
                    Text("Cancel")
                }
                .buttonStyle(LiquidButtonStyle())
            }

        case .loading:
            HStack(spacing: 10) {
                ProgressView()
                Text(provider == .onDevice ? "Thinking on this device…" : "Waiting for \(label)…")
                    .font(.footnote).foregroundStyle(.secondary)
            }

        case .answer(let text):
            Text("⚠ AI-generated, may be wrong. Check it against the evidence above and review any command before you run it.")
                .font(.caption).foregroundStyle(.secondary)
            Text(text)
                .font(.subheadline)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Palette.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            HStack(spacing: 8) {
                Button {
                    model.copy(text)
                } label: {
                    Label("Copy answer", systemImage: "doc.on.doc")
                }
                .buttonStyle(LiquidButtonStyle())
                Button {
                    phase = .preview(buildPayload(result))
                } label: {
                    Label("Ask again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(LiquidButtonStyle())
            }

        case .error(let message):
            Text("✕ \(message)").font(.footnote).foregroundStyle(Palette.red)
            HStack(spacing: 8) {
                Button {
                    phase = .preview(buildPayload(result))
                } label: {
                    Text("Back to preview")
                }
                .buttonStyle(LiquidButtonStyle())
                Button {
                    model.tab = .settings
                } label: {
                    Text("Open Settings")
                }
                .buttonStyle(LiquidButtonStyle())
            }
        }
    }

    private func send(_ payload: AiPayload) {
        phase = .loading
        Task { @MainActor in
            do {
                let answer = try await model.runAI(AiRequest(system: payload.system, user: payload.user))
                phase = .answer(answer)
            } catch {
                phase = .error(error.localizedDescription)
            }
        }
    }
}
