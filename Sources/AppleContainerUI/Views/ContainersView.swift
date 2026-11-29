import SwiftUI

struct ContainersView: View {
    let runtime: ContainerRuntime
    @State private var search = ""
    @State private var showingCreate = false
    @State private var selectedLogs: String?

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
                        Spacer()
                        TextField("Search containers", text: $search)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 230)
                    }
                    .padding(17)

                    Table(filteredContainers) {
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
                                Button("Logs") {
                                    Task {
                                        selectedLogs = await runtime.logs(for: item)
                                    }
                                }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                            .padding(.vertical, 2)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Create Container")
                .font(.title2.weight(.bold))

            Form {
                TextField("Container name", text: $name)
                TextField("Image", text: $image)
                TextField("Publish port (optional)", text: $publishPort)
                    .help("Example: 8080:80")
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Create") {
                    Task {
                        await runtime.createContainer(name: name, image: image, publishPort: publishPort)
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
