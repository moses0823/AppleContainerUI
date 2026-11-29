import SwiftUI

struct LogsView: View {
    @ObservedObject var runtime: ContainerRuntime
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
        .padding(.vertical, 28)
        .padding(.horizontal, 40)
        .onAppear(perform: loadLogs)
    }

    private func loadLogs() {
        guard !selectedContainer.isEmpty,
              let container = runtime.containers.first(where: { $0.id == selectedContainer }) else {
            Task {
                logText = await runtime.execute(["system", "logs", "--last", "10m"])
            }
            return
        }
        Task {
            logText = await runtime.logs(for: container)
        }
    }
}

struct TerminalView: View {
    @ObservedObject var runtime: ContainerRuntime
    enum TerminalMode: String, CaseIterable, Identifiable {
        case host = "Host Terminal"
        case container = "Container Terminal"
        var id: String { rawValue }
    }

    @State private var mode: TerminalMode = .host
    @State private var command = ""
    @State private var commandHistory: [String] = []
    @State private var historyIndex: Int?
    @State private var historyDraft = ""
    @State private var selectedContainer = ""
    @State private var output = [
        "$ container list --all",
        ""
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Terminal", subtitle: "Command line interface.") {
                Picker("", selection: $mode) {
                    ForEach(TerminalMode.allCases) { item in
                        Text(LocalizedStringKey(item.rawValue)).tag(item)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 270)
            }

            GlassCard(padding: 0) {
                VStack(spacing: 0) {
                    if mode == .container {
                        HStack(spacing: 10) {
                            Text("Container")
                                .font(.caption.weight(.semibold))
                            Picker("Container", selection: $selectedContainer) {
                                Text("Select a container").tag("")
                                ForEach(runtime.containers.filter(\.isRunning)) { container in
                                    Text(container.name).tag(container.id)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 220)
                            Spacer()
                            Text(selectedContainer.isEmpty
                                 ? LocalizedStringKey("Not connected")
                                 : LocalizedStringKey("Connected"))
                                .font(.caption)
                                .foregroundStyle(selectedContainer.isEmpty ? Color.secondary : Color.green)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .overlay(Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1), alignment: .bottom)
                    }

                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(Array(output.enumerated()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(line.hasPrefix("$") ? .cyan : .secondary)
                                        .textSelection(.enabled)
                                }
                                Text("").id("terminal-bottom")
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .padding(18)
                        }
                        .frame(maxHeight: .infinity)
                        .onChange(of: output.count) { _ in
                            proxy.scrollTo("terminal-bottom", anchor: .bottom)
                        }
                    }
                    .background(Color(nsColor: .textBackgroundColor).opacity(0.28))

                    HStack(spacing: 8) {
                        Text(prompt)
                            .foregroundStyle(.green)
                            .font(.system(.caption, design: .monospaced))
                        TerminalCommandField(
                            text: $command,
                            placeholder: mode == .host ? "list --all" : "ls -la",
                            onSubmit: runCommand,
                            onHistoryUp: moveHistoryUp,
                            onHistoryDown: moveHistoryDown
                        )
                        .frame(height: 24)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(.ultraThinMaterial)
                    .overlay(Rectangle().fill(Color.primary.opacity(0.10)).frame(height: 1), alignment: .top)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func runCommand() {
        Task { await executeCommand() }
    }

    private func executeCommand() async {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        output.append(prompt + " " + trimmed)
        if commandHistory.last != trimmed {
            commandHistory.append(trimmed)
        }
        historyIndex = nil
        historyDraft = ""

        let result: String
        if mode == .container {
            guard !selectedContainer.isEmpty else {
                result = runtime.localizedString("Select a running container first.")
                output.append(result)
                command = ""
                return
            }
            let arguments = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
            result = await runtime.executeInContainer(selectedContainer, arguments: arguments)
        } else {
            let arguments = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
            result = await runtime.execute(arguments)
        }
        output.append(contentsOf: result.isEmpty ? [""] : result.components(separatedBy: .newlines))
        command = ""
        Task { await runtime.refresh() }
    }

    private func moveHistoryUp() {
        guard !commandHistory.isEmpty else { return }
        if let historyIndex {
            self.historyIndex = max(0, historyIndex - 1)
        } else {
            historyDraft = command
            historyIndex = commandHistory.count - 1
        }
        command = commandHistory[historyIndex ?? 0]
    }

    private func moveHistoryDown() {
        guard let historyIndex else { return }
        if historyIndex + 1 < commandHistory.count {
            self.historyIndex = historyIndex + 1
            command = commandHistory[historyIndex + 1]
        } else {
            self.historyIndex = nil
            command = historyDraft
            historyDraft = ""
        }
    }

    private var prompt: String {
        if mode == .container {
            return selectedContainer.isEmpty ? "container $" : "\(selectedContainer) $"
        }
        return "container $"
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
    @ObservedObject var runtime: ContainerRuntime
    @StateObject private var updateService = AppUpdateService()
    @AppStorage("appLanguage") private var languageIdentifier = AppLanguage.system.rawValue

    private var appLanguage: AppLanguage {
        AppLanguage(rawValue: languageIdentifier) ?? .system
    }

    private var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    }

    private var updateStatusMessage: String? {
        switch updateService.state {
        case .idle:
            nil
        case .checking:
            appLanguage.localizedString("Checking for updates...")
        case .downloading(let version):
            appLanguage.localizedFormat("Downloading version %@...", version)
        case .openingDiskImage(let version):
            appLanguage.localizedFormat("Opening version %@ disk image...", version)
        case .upToDate(let version):
            appLanguage.localizedFormat("You're up to date (version %@).", version)
        case .noTags:
            appLanguage.localizedString("No version tags were found.")
        case .tagHasNoRelease(let version):
            appLanguage.localizedFormat("No GitHub Release is attached to tag %@.", version)
        case .noDMG(let version):
            appLanguage.localizedFormat("The release for version %@ has no DMG asset.", version)
        case .openedDiskImage(let version, let filename):
            appLanguage.localizedFormat(
                "Version %@ was downloaded to Downloads as %@ and opened. Drag the app to Applications to install.",
                version,
                filename
            )
        case .needsMount(let version, let filename):
            appLanguage.localizedFormat(
                "Version %@ was downloaded to Downloads as %@, but macOS could not open it automatically.",
                version,
                filename
            )
        case .failed(let message):
            appLanguage.localizedFormat("Update check failed: %@", message)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Settings", subtitle: "Configure ContainerUI and runtime preferences.") {}

            SettingsPanel(title: "Runtime") {
                SettingRow(title: "Container CLI", subtitle: "Apple Container executable", trailing: AnyView(Text("Auto Detect").foregroundStyle(.secondary)))
                SettingRow(title: "Runtime Status", subtitle: "Current runtime connection", trailing: AnyView(StatusBadge(isRunning: runtime.isConnected, runningText: "Connected", stoppedText: "Stopped")))
            }

            SettingsPanel(title: "Language") {
                SettingRow(
                    title: "App Language",
                    subtitle: "Choose the language used by ContainerUI.",
                    trailing: AnyView(
                        Picker("App Language", selection: $languageIdentifier) {
                            ForEach(AppLanguage.allCases) { language in
                                Text(language.title)
                                    .tag(language.rawValue)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 180)
                    )
                )
            }

            SettingsPanel(title: "Updates") {
                SettingRow(
                    title: "Software Updates",
                    subtitle: "Check GitHub for a newer version tag and download its DMG.",
                    trailing: AnyView(
                        Button("Check for Updates") {
                            Task {
                                await updateService.checkForUpdates(currentVersion: currentVersion)
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(updateService.state.isWorking)
                    )
                )

                if let updateStatusMessage {
                    HStack(alignment: .top, spacing: 9) {
                        if updateService.state.isWorking {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(updateStatusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 17)
                    .padding(.vertical, 12)
                }

                if case .needsMount = updateService.state {
                    Button("Open Downloaded Disk Image") {
                        updateService.openDownloadedDiskImage()
                    }
                    .buttonStyle(.bordered)
                    .padding(.horizontal, 17)
                    .padding(.bottom, 14)
                }
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 40)
    }
}

struct SettingsPanel<Content: View>: View {
    let title: LocalizedStringKey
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
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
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
