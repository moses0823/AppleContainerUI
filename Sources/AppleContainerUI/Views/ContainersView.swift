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
                        TableColumn("Status") { item in StatusBadge(isRunning: item.isRunning) }
                        TableColumn("Ports") { item in
                            Text(item.ports).foregroundStyle(.secondary)
                        }
                        TableColumn("Actions") { item in
                            HStack(spacing: 6) {
                                Button(item.isRunning ? "Stop" : "Start") {
                                    Task { await runtime.toggle(item) }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .frame(width: 58)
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
        .padding(28)
        .sheet(isPresented: $showingCreate) {
            CreateContainerSheet(runtime: runtime)
        }
        .sheet(item: $selectedLogs) { logText in
            VStack(alignment: .leading, spacing: 12) {
                Text("Container Logs")
                    .font(.headline)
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
    @State private var command = "sleep infinity"

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Create Container")
                .font(.title2.weight(.bold))

            Form {
                TextField("Container name", text: $name)
                TextField("Image", text: $image)
                TextField("Publish port (optional)", text: $publishPort)
                    .help("Example: 8080:80")
                TextField("Command (optional)", text: $command)
                    .help("Example: sleep infinity")
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Create") {
                    Task {
                        await runtime.createContainer(name: name, image: image, publishPort: publishPort, command: command)
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          image.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 460)
    }
}
