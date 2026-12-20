import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    @State private var renameTarget: HistoryEntry?
    @State private var renameText = ""
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text(model.settings.hist
                             ? "Entries are stored only on this device. " + (model.settings.full ? "Full logs are saved with entries (change in Settings)." : "Full logs are not stored; only summaries.")
                             : "History saving is turned off in Settings.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    if !model.history.isEmpty {
                        HStack {
                            Spacer()
                            Button {
                                confirmClear = true
                            } label: {
                                Label("Clear history", systemImage: "trash")
                            }
                            .buttonStyle(LiquidButtonStyle())
                        }
                    }

                    if model.history.isEmpty {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("No saved analyses yet", systemImage: "clock.arrow.circlepath")
                                    .font(.headline)
                                Text("Analyses you run will appear here.")
                                    .font(.footnote).foregroundStyle(.secondary)
                                Button {
                                    model.tab = .analyze
                                } label: {
                                    Label("New analysis", systemImage: "plus")
                                }
                                .buttonStyle(LiquidButtonStyle(prominent: true))
                            }
                        }
                    } else {
                        ForEach(model.history) { entry in
                            entryCard(entry)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .navigationTitle("History")
            .alert("Rename", isPresented: Binding(
                get: { renameTarget != nil },
                set: { if !$0 { renameTarget = nil } }
            )) {
                TextField("Title", text: $renameText)
                Button("Save") {
                    if let target = renameTarget { model.renameHistory(target.id, renameText) }
                    renameTarget = nil
                }
                Button("Cancel", role: .cancel) { renameTarget = nil }
            }
            .alert("Clear all history?", isPresented: $confirmClear) {
                Button("Clear all", role: .destructive) { model.clearHistory() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes every saved analysis from this device.")
            }
        }
    }

    private func entryCard(_ entry: HistoryEntry) -> some View {
        GlassCard {
            Text(entry.title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                Tag(text: entry.language + (entry.application != entry.language ? " • \(entry.application)" : ""))
                Tag(text: "\(entry.confidence)%")
            }
            Text("\(dateText(entry.ts)) • \(entry.errorType)")
                .font(.caption).foregroundStyle(.secondary)
            Text(entry.summary)
                .font(.footnote)
            HStack(spacing: 8) {
                Button {
                    model.reopen(entry)
                } label: {
                    Label("Reopen", systemImage: "arrow.up.right.square")
                }
                .buttonStyle(LiquidButtonStyle(prominent: true))
                Button {
                    renameText = entry.title
                    renameTarget = entry
                } label: {
                    Text("Rename")
                }
                .buttonStyle(LiquidButtonStyle())
                Button(role: .destructive) {
                    model.deleteHistory(entry.id)
                } label: {
                    Text("Delete")
                }
                .buttonStyle(LiquidButtonStyle())
            }
        }
    }

    private func dateText(_ ms: Double) -> String {
        let date = Date(timeIntervalSince1970: ms / 1000)
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}
