import SwiftUI

struct ImagesView: View {
    @ObservedObject var runtime: ContainerRuntime
    @State private var showingPull = false
    @State private var searchText = ""

    private var filteredImages: [ImageItem] {
        guard !searchText.isEmpty else { return runtime.images }
        return runtime.images.filter {
            $0.repository.localizedCaseInsensitiveContains(searchText) ||
            $0.tag.localizedCaseInsensitiveContains(searchText) ||
            $0.imageID.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Images", subtitle: "Manage local container images and registries.") {
                Button { showingPull = true } label: { Label("Pull Image", systemImage: "arrow.down") }
                    .buttonStyle(.borderedProminent)
            }
            DataPanel(
                title: "Local Images",
                trailing: AnyView(
                    TextField("Search images", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                )
            ) {
                Table(filteredImages) {
                    TableColumn("Repository") { Text($0.repository).fontWeight(.semibold) }
                    TableColumn("Tag") { Text($0.tag) }
                    TableColumn("Image ID") { Text($0.imageID).monospaced().foregroundStyle(.secondary) }
                    TableColumn("Size") { Text($0.size) }
                    TableColumn("Actions") { _ in
                        Button("...", action: {})
                            .buttonStyle(.borderless)
                    }
                }
                .frame(height: 250)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 40)
        .sheet(isPresented: $showingPull) {
            PullImageSheet(runtime: runtime)
        }
    }
}

struct PullImageSheet: View {
    let runtime: ContainerRuntime
    @Environment(\.dismiss) private var dismiss
    @State private var reference = "docker.io/library/nginx:latest"

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Pull Image")
                .font(.title2.weight(.bold))
            TextField("Image reference", text: $reference)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Pull") {
                    Task {
                        await runtime.pullImage(reference)
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(reference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 460)
    }
}

struct VolumesView: View {
    @ObservedObject var runtime: ContainerRuntime
    @State private var searchText = ""

    private var filteredVolumes: [VolumeItem] {
        guard !searchText.isEmpty else { return runtime.volumes }
        return runtime.volumes.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.attachedTo.localizedCaseInsensitiveContains(searchText) ||
            $0.size.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Volumes", subtitle: "Persistent storage for your containers.") {
                Button { } label: { Label("Create Volume", systemImage: "plus") }
                    .buttonStyle(.borderedProminent)
            }
            DataPanel(
                title: "Storage Volumes",
                trailing: AnyView(
                    TextField("Search volumes", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                )
            ) {
                Table(filteredVolumes) {
                    TableColumn("Name") { Text($0.name).fontWeight(.semibold) }
                    TableColumn("Driver") { _ in Text("Local") }
                    TableColumn("Size") { Text($0.size) }
                    TableColumn("Attached To") { Text($0.attachedTo) }
                    TableColumn("Actions") { _ in
                        Button("...", action: {}).buttonStyle(.borderless)
                    }
                }
                .frame(height: 220)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 40)
    }
}

struct NetworksView: View {
    @ObservedObject var runtime: ContainerRuntime

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "Networks", subtitle: "Container networking and connectivity.") {
                Button { } label: { Label("Create Network", systemImage: "plus") }
                    .buttonStyle(.borderedProminent)
            }
            DataPanel(title: "Network List") {
                Table(runtime.networks) {
                    TableColumn("Name") { Text($0.name).fontWeight(.semibold) }
                    TableColumn("Driver") { _ in Text("Virtual Network") }
                    TableColumn("Containers") { _ in Text("-") }
                    TableColumn("Status") { _ in StatusBadge(isRunning: true, runningText: "Active") }
                    TableColumn("Actions") { _ in
                        Button("...", action: {}).buttonStyle(.borderless)
                    }
                }
                .frame(height: 180)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 40)
    }
}


struct DataPanel<Content: View>: View {
    let title: LocalizedStringKey
    var trailing: AnyView? = nil
    @ViewBuilder var content: Content

    var body: some View {
        GlassCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    trailing
                }
                .padding(17)
                content
            }
        }
    }
}
