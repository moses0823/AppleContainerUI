import SwiftUI

struct ContainersView: View {
    @ObservedObject var runtime: ContainerRuntime
    @State private var search = ""
    @State private var showingCreate = false
    @State private var selectedLogs: String?
    @State private var containerToDelete: ContainerItem?
    @State private var containerToEdit: ContainerItem?

    var filteredContainers: [ContainerItem] {
        guard !search.isEmpty else { return runtime.containers }
        return runtime.containers.filter {
            $0.name.localizedCaseInsensitiveContains(search) ||
            $0.image.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Containers", subtitle: "Manage and monitor your containers.") {
                Button { showingCreate = true } label: {
                    Label("Create Container", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            GlassCard(padding: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("All Containers").font(.headline)
                        if let lastRefresh = runtime.lastContainerRefresh {
                            Text("Updated \(lastRefresh, style: .relative)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        Spacer()
                        Button {
                            Task { await runtime.refreshContainers() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .buttonStyle(.borderless)
                        .help("Refresh container status")
                        TextField("Search containers", text: $search)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 230)
                    }
                    .padding(17)

                    Table(of: ContainerItem.self) {
                        TableColumn("Name") { item in
                            Label(item.name, systemImage: "shippingbox")
                                .fontWeight(.semibold)
                        }
                        TableColumn("Image") { item in Text(item.image) }
                        TableColumn("Status") { item in
                            StatusBadge(
                                isRunning: item.isRunning,
                                pendingText: runtime.pendingContainerOperations[item.id]
                                    .map { LocalizedStringKey($0.statusKey) }
                            )
                        }
                        TableColumn("Ports") { item in
                            Text(item.ports).foregroundStyle(.secondary)
                        }
                        TableColumn("Actions") { item in
                            HStack(spacing: 6) {
                                Button(item.isRunning
                                       ? LocalizedStringKey("Stop")
                                       : LocalizedStringKey("Start")) {
                                    Task { await runtime.toggle(item) }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .frame(width: 58)
                                .disabled(runtime.pendingContainerOperations[item.id] != nil)
                                Button {
                                    Task {
                                        selectedLogs = await runtime.logs(for: item)
                                    }
                                } label: {
                                    Image(systemName: "doc.text")
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .help("View logs")
                            }
                            .padding(.vertical, 2)
                        }
                    } rows: {
                        ForEach(filteredContainers) { item in
                            TableRow(item)
                                .contextMenu {
                                    Button {
                                        containerToEdit = item
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        containerToDelete = item
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .frame(minHeight: 250)
                }
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 40)
        .sheet(isPresented: $showingCreate) {
            CreateContainerSheet(runtime: runtime)
        }
        .sheet(item: $selectedLogs) { logText in
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Container Logs")
                        .font(.headline)
                    Spacer()
                    Button {
                        selectedLogs = nil
                    } label: {
                        Label("Close", systemImage: "xmark")
                    }
                    .keyboardShortcut(.cancelAction)
                }
                ScrollView {
                    Text(logText)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
            .padding(20)
            .frame(width: 760, height: 460)
        }
        .confirmationDialog(
            "Delete \(containerToDelete?.name ?? "container")?",
            isPresented: Binding(
                get: { containerToDelete != nil },
                set: { if !$0 { containerToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Container", role: .destructive) {
                guard let container = containerToDelete else { return }
                containerToDelete = nil
                Task { await runtime.delete(container) }
            }
            Button("Cancel", role: .cancel) {
                containerToDelete = nil
            }
        } message: {
            Text("This permanently deletes the container and its writable filesystem.")
        }
        .sheet(item: $containerToEdit) { container in
            EditContainerSheet(container: container, runtime: runtime)
        }
    }

    struct EditContainerSheet: View {
        let container: ContainerItem
        let runtime: ContainerRuntime
        @Environment(\.dismiss) private var dismiss
        @State private var displayName: String

        init(container: ContainerItem, runtime: ContainerRuntime) {
            self.container = container
            self.runtime = runtime
            _displayName = State(initialValue: container.name)
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 16) {
                Label("Edit Container", systemImage: "pencil")
                    .font(.title2.weight(.semibold))
                TextField("Display name", text: $displayName)
                        .textFieldStyle(.roundedBorder)
                Text("Only the name shown in ContainerUI changes. The actual container ID and configuration stay unchanged.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                LabeledContent("Container ID", value: container.id)
                        .font(.caption)
                HStack {
                    Spacer()
                        Button("Cancel") { dismiss() }
                            .keyboardShortcut(.cancelAction)
                        Button("Save") {
                            Task {
                                await runtime.rename(container, to: displayName)
                                dismiss()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(24)
            .frame(width: 480)
        }
    }
}

extension String: @retroactive Identifiable {
    public var id: String { self }
}

struct CreateContainerSheet: View {
    let runtime: ContainerRuntime
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var image = "docker.io/library/debian:stable"
    @State private var publishPort = ""
    @State private var cpus = 1
    @State private var memoryGiB = min(2, HostResourceLimits.memoryGiB)
    @State private var command = "sleep infinity"
    @State private var showingMemoryWarning = false

    private var memoryLimitIsHigh: Bool {
        memoryGiB * 2 > HostResourceLimits.memoryGiB
    }

    private var memoryLimitUsesAllAvailableRAM: Bool {
        memoryGiB >= HostResourceLimits.memoryGiB
    }

    private var memoryLimitWarningColor: Color {
        if memoryLimitUsesAllAvailableRAM {
            return .red
        }
        return memoryLimitIsHigh ? .yellow : .primary
    }

    private var memoryWarningTitle: LocalizedStringKey {
        memoryLimitUsesAllAvailableRAM ? "Use All Available Memory?" : "High Memory Limit"
    }

    private var memoryWarningMessage: LocalizedStringKey {
        if memoryLimitUsesAllAvailableRAM {
            return "This container may use the full \(HostResourceLimits.memoryGiB) GiB memory limit available on this Mac, leaving little memory for macOS and other apps."
        }
        return "This container may use \(memoryGiB) GiB, more than half of this Mac's \(HostResourceLimits.memoryGiB) GiB of RAM, leaving less memory for macOS and other apps."
    }

    private var cpuLimit: Binding<Int> {
        Binding(
            get: { cpus },
            set: { cpus = min(max($0, 1), HostResourceLimits.cpuCount) }
        )
    }

    private var memoryLimit: Binding<Int> {
        Binding(
            get: { memoryGiB },
            set: { memoryGiB = min(max($0, 1), HostResourceLimits.memoryGiB) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Create Container")
                .font(.title2.weight(.bold))

            VStack(spacing: 14) {
                inputRow("Container name") {
                    TextField("Required", text: $name)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Container name")
                }
                inputRow("Image") {
                    TextField("Image", text: $image)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Image")
                }
                inputRow("Publish port") {
                    TextField("Optional", text: $publishPort)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Publish port (optional)")
                        .help("Example: 8080:80")
                }
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("CPU limit")
                        Text("Maximum \(HostResourceLimits.cpuCount) cores on this Mac")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 150, alignment: .leading)
                    Spacer(minLength: 0)
                    TextField("CPUs", value: cpuLimit, format: .number)
                        .multilineTextAlignment(.trailing)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)
                        .accessibilityLabel("CPU limit")
                    Stepper("CPU limit", value: cpuLimit, in: 1...HostResourceLimits.cpuCount)
                        .labelsHidden()
                        .fixedSize()
                }
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("Memory limit")
                                .foregroundStyle(memoryLimitWarningColor)
                            if memoryLimitIsHigh {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(memoryLimitWarningColor)
                                    .accessibilityLabel(
                                        memoryLimitUsesAllAvailableRAM
                                            ? "Maximum memory limit"
                                            : "High memory limit"
                                    )
                            }
                        }
                        if memoryLimitIsHigh {
                            Text(memoryLimitUsesAllAvailableRAM
                                 ? LocalizedStringKey("Warning: full RAM limit")
                                 : LocalizedStringKey("Warning: over half of RAM"))
                                .font(.caption)
                                .foregroundStyle(memoryLimitWarningColor)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("Maximum \(HostResourceLimits.memoryGiB) GiB on this Mac")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(width: 150, alignment: .leading)
                    Spacer(minLength: 0)
                    TextField("GiB", value: memoryLimit, format: .number)
                        .multilineTextAlignment(.trailing)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)
                        .accessibilityLabel("Memory limit in GiB")
                    Stepper("Memory limit", value: memoryLimit, in: 1...HostResourceLimits.memoryGiB)
                        .labelsHidden()
                        .fixedSize()
                }
                inputRow("Command") {
                    TextField("Optional", text: $command)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Command (optional)")
                        .help("Example: sleep infinity")
                }
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Create") {
                    requestCreate()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          image.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 520)
        .alert(memoryWarningTitle, isPresented: $showingMemoryWarning) {
            Button("Cancel", role: .cancel) {}
            Button("Create Anyway") {
                createContainer()
            }
        } message: {
            Text(memoryWarningMessage)
        }
    }

    private func inputRow<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .frame(width: 150, alignment: .leading)
            content()
                .frame(maxWidth: .infinity)
        }
    }

    private func requestCreate() {
        if memoryLimitIsHigh {
            showingMemoryWarning = true
        } else {
            createContainer()
        }
    }

    private func createContainer() {
        Task {
            await runtime.createContainer(
                name: name,
                image: image,
                publishPort: publishPort,
                cpus: cpus,
                memoryGiB: memoryGiB,
                command: command
            )
            dismiss()
        }
    }
}
