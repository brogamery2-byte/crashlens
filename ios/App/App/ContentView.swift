import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack(alignment: .bottom) {
            AppBackground()
            TabView(selection: $model.tab) {
                AnalyzeView()
                    .tabItem { Label("Analyze", systemImage: "magnifyingglass") }
                    .tag(AppTab.analyze)
                HistoryView()
                    .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                    .tag(AppTab.history)
                FormatsView()
                    .tabItem { Label("Formats", systemImage: "list.bullet.rectangle") }
                    .tag(AppTab.formats)
                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(AppTab.settings)
                AboutView()
                    .tabItem { Label("About", systemImage: "info.circle") }
                    .tag(AppTab.about)
            }
            if let toast = model.toast {
                Text(toast)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassCard(cornerRadius: 22)
                    .padding(.bottom, 68)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.toast)
    }
}

struct AnalyzeView: View {
    @EnvironmentObject var model: AppModel
    @State private var showImporter = false

    var body: some View {
        NavigationStack {
            Group {
                if let result = model.result {
                    ResultView(result: result)
                } else {
                    InputView(showImporter: $showImporter)
                }
            }
            .navigationTitle(model.result == nil ? "CrashLens" : "Analysis")
            .navigationBarTitleDisplayMode(model.result == nil ? .large : .inline)
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, .data], allowsMultipleSelection: false) { outcome in
                switch outcome {
                case .success(let urls):
                    if let url = urls.first { model.loadFile(url) }
                case .failure(let error):
                    model.notice = Notice(kind: .err, title: "Could not open the file", body: error.localizedDescription)
                }
            }
        }
    }
}

private struct InputView: View {
    @EnvironmentObject var model: AppModel
    @Binding var showImporter: Bool
    @FocusState private var editorFocused: Bool

    private var lineCount: Int {
        model.rawInput.isEmpty ? 0 : model.rawInput.utf8.reduce(1) { $0 + ($1 == 10 ? 1 : 0) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header

                VStack(spacing: 10) {
                    Button {
                        editorFocused = false
                        model.runAnalysis()
                    } label: {
                        Label("Analyze", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(LiquidButtonStyle(prominent: true))
                    .opacity(model.busy ? 0.6 : 1)
                    .disabled(model.busy)

                    HStack(spacing: 8) {
                        Button {
                            model.pasteFromClipboard()
                        } label: {
                            Label("Paste", systemImage: "doc.on.clipboard")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(LiquidButtonStyle())

                        Button {
                            showImporter = true
                        } label: {
                            Label("Upload", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(LiquidButtonStyle())
                    }

                    HStack(spacing: 8) {
                        Menu {
                            ForEach(Array(SAMPLES.enumerated()), id: \.offset) { _, sample in
                                Button(sample.name) { model.loadExample(sample.name, sample.text) }
                            }
                        } label: {
                            Label("Examples", systemImage: "list.bullet.rectangle")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                        }
                        .glassCard(cornerRadius: 22)

                        Button {
                            model.clearInput()
                        } label: {
                            Label("Clear", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(LiquidButtonStyle())
                    }
                }

                if let notice = model.notice {
                    NoticeView(notice: notice)
                }

                editorCard

                Text("Analysis runs on this device. Nothing is uploaded, and nothing from your log is ever executed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass.circle.fill")
                .font(.system(size: 46))
                .foregroundStyle(Palette.accent)
                .symbolRenderingMode(.hierarchical)
            Text("Turn scary errors into understandable answers.")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Paste a stack trace or upload a log. CrashLens explains what happened and what to try.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    private var editorCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let held = model.heldText, let name = model.heldName {
                HStack(spacing: 12) {
                    Image(systemName: "doc.text.fill").font(.title2).foregroundStyle(Palette.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Large log loaded").font(.subheadline.weight(.semibold))
                        Text(name).font(.system(.footnote, design: .monospaced)).lineLimit(2)
                        Text(String(format: "%.1f MB • %d lines", Double(held.utf8.count) / 1_000_000.0, model.heldLines))
                            .font(.caption).foregroundStyle(.secondary)
                        Text("The whole file is scanned. It is not copied into the editor.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            } else {
                ZStack(alignment: .topLeading) {
                    if model.rawInput.isEmpty {
                        Text("Paste an error, stack trace or log, or upload a file.")
                            .font(.system(size: model.settings.fs, design: .monospaced))
                            .foregroundStyle(.secondary.opacity(0.8))
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $model.rawInput)
                        .font(.system(size: model.settings.fs, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .focused($editorFocused)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .frame(minHeight: 300)
                }
                HStack {
                    Text(model.rawInput.isEmpty ? "No input yet" : "\(lineCount.formatted()) lines • \(model.rawInput.count.formatted()) characters")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 24)
    }
}
