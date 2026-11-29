import SwiftUI

struct LogsView: View {
    let runtime: ContainerRuntime
    @State private var selectedContainer = ""
    @State private var logText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Logs", subtitle: "Container runtime and application logs.") {
                Button { } label: { Label("Export", systemImage: "square.and.arrow.down") }
                    .buttonStyle(.bordered)
            }
            GlassCard(padding: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Log Viewer").font(.headline)
                        Spacer()
                        Picker("Container", selection: $selectedContainer) {
                            Text("All Containers").tag("")
                            ForEach(runtime.containers) { container in
                                Text(container.name).tag(container.id)
                            }
                        }
                        .frame(width: 170)
                        .onChange(of: selectedContainer) { _ in
                            loadLogs()
                        }
                    }
                    .padding(17)
                    .overlay(Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1), alignment: .bottom)

                    TerminalTextView(lines: logText.isEmpty ? ["No logs available"] : logText.components(separatedBy: .newlines))
                }
            }
        }
        .padding(28)
        .onAppear(perform: loadLogs)
    }

    private func loadLogs() {
        guard !selectedContainer.isEmpty,
              let container = runtime.containers.first(where: { $0.id == selectedContainer }) else {
            logText = runtime.execute(["system", "logs", "-n", "200"])
            return
        }
        Task {
            logText = await runtime.logs(for: container)
        }
    }
}

struct TerminalView: View {
    let runtime: ContainerRuntime
    @State private var command = ""
    @State private var output = [
        "Type a container command without the \"container\" prefix",
        "Example: list --all",
        ""
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Terminal", subtitle: "Command line interface.") {
                Button { } label: { Label("New Session", systemImage: "plus") }
                    .buttonStyle(.bordered)
            }
            TerminalTextView(lines: output, minHeight: 420)
            HStack {
                Text("$ container")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                TextField("list --all", text: $command)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(runCommand)
                Button("Run", action: runCommand)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(28)
    }

    private func runCommand() {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let arguments = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        output.append("$ container " + trimmed)
        let result = runtime.execute(arguments)
        output.append(contentsOf: result.isEmpty ? [""] : result.components(separatedBy: .newlines))
        command = ""
        Task { await runtime.refresh() }
    }
}

struct TerminalTextView: View {
    let lines: [String]
    var minHeight: CGFloat = 330

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(line.contains("DEBUG") ? .cyan : .secondary)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .padding(18)
        }
        .background(Color(nsColor: .textBackgroundColor).opacity(0.35))
    }
}

struct SettingsView: View {
    let runtime: ContainerRuntime
    @AppStorage("autoStart") private var autoStart = true
    @State private var theme = "Dark"

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Settings", subtitle: "Configure ContainerUI and runtime preferences.") {}

            SettingsPanel(title: "Runtime") {
                SettingRow(title: "Container CLI", subtitle: "Apple Container executable", trailing: AnyView(Text("Auto Detect").foregroundStyle(.secondary)))
                SettingRow(title: "Runtime Status", subtitle: "Current runtime connection", trailing: AnyView(StatusBadge(isRunning: runtime.isConnected, runningText: "Connected", stoppedText: "Stopped")))
                SettingRow(title: "Auto Start", subtitle: "Start runtime when ContainerUI launches", trailing: AnyView(Toggle("", isOn: $autoStart).labelsHidden()))
                HStack {
                    Spacer()
                    Button("Start") {
                        Task { await runtime.start() }
                    }
                    .disabled(runtime.isConnected)
                    Button("Stop") {
                        Task { await runtime.stopRuntime() }
                    }
                    .disabled(!runtime.isConnected)
                }
                .padding(.bottom, 14)
            }

            SettingsPanel(title: "Appearance") {
                SettingRow(title: "Theme", subtitle: "Application appearance", trailing: AnyView(
                    Picker("", selection: $theme) {
                        Text("Dark").tag("Dark")
                        Text("Light").tag("Light")
                        Text("System").tag("System")
                    }
                    .labelsHidden()
                    .frame(width: 130)
                ))
            }
        }
        .padding(28)
    }
}

struct SettingsPanel<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        GlassCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.headline).padding(17)
                    .overlay(Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1), alignment: .bottom)
                content.padding(.horizontal, 17)
            }
        }
    }
}

struct SettingRow: View {
    let title: String
    let subtitle: String
    let trailing: AnyView

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).fontWeight(.semibold)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            trailing
        }
        .padding(.vertical, 14)
        .overlay(Rectangle().fill(Color.primary.opacity(0.06)).frame(height: 1), alignment: .bottom)
    }
}
