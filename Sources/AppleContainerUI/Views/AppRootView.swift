import SwiftUI

struct AppRootView: View {
    @State private var destination: NavigationDestination = .overview
    @StateObject private var runtime = ContainerRuntime()

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $destination, runtime: runtime)
        } detail: {
            VStack(spacing: 0) {
                TopBarView(destination: destination, runtime: runtime)
                if destination == .terminal {
                    TerminalView(runtime: runtime)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(nsColor: .windowBackgroundColor))
                } else {
                    ScrollView {
                        switch destination {
                        case .overview:
                            OverviewView(containers: runtime.containers, openContainers: { destination = .containers })
                        case .containers:
                            ContainersView(runtime: runtime)
                        case .images:
                            ImagesView(runtime: runtime)
                        case .volumes:
                            VolumesView(runtime: runtime)
                        case .networks:
                            NetworksView(runtime: runtime)
                        case .logs:
                            LogsView(runtime: runtime)
                        case .terminal:
                            EmptyView()
                        case .settings:
                            SettingsView(runtime: runtime)
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .background(Color(nsColor: .windowBackgroundColor))
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 235, max: 260)
        .task {
            runtime.startPolling()
        }
        .alert("Apple Container", isPresented: .init(
            get: { runtime.errorMessage != nil },
            set: { if !$0 { runtime.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(runtime.errorMessage ?? "")
        }
    }
}

struct SidebarView: View {
    @Binding var selection: NavigationDestination
    @ObservedObject var runtime: ContainerRuntime

    var body: some View {
        List(selection: $selection) {
            ForEach(["Workspace", "Tools", "Preferences"], id: \.self) { section in
                Section(section) {
                    ForEach(NavigationDestination.allCases.filter { $0.section == section }) { item in
                        Label(item.rawValue, systemImage: item.systemImage)
                            .tag(item)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 9) {
                Circle()
                    .fill(runtime.isConnected ? .green : .secondary)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Container")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(runtime.isConnected ? "Runtime Connected" : "Runtime Unavailable")
                        .font(.caption.weight(.semibold))
                }
                Spacer()
            }
            .padding(12)
            .background(.ultraThinMaterial)
            .overlay(Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1), alignment: .top)
        }
    }
}

struct TopBarView: View {
    let destination: NavigationDestination
    @ObservedObject var runtime: ContainerRuntime

    var body: some View {
        HStack {
            Text("ContainerUI")
                .foregroundStyle(.secondary)
            Text("/")
                .foregroundStyle(.tertiary)
            Text(destination.rawValue)
                .fontWeight(.semibold)
            Spacer()
            Button {
                Task { await runtime.refresh() }
            } label: {
                Image(systemName: runtime.isLoading ? "arrow.clockwise" : "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .frame(width: 28, height: 28)
            .background(.ultraThinMaterial, in: Circle())
            .disabled(runtime.isLoading)
            Button(action: {}) {
                Image(systemName: "bell")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .frame(width: 28, height: 28)
            .background(.ultraThinMaterial, in: Circle())

            Text("M")
                .font(.caption.weight(.semibold))
                .frame(width: 30, height: 30)
                .background(Color.accentColor.opacity(0.16), in: Circle())
        }
        .padding(.horizontal, 28)
        .frame(height: 58)
        .background(.regularMaterial)
        .overlay(Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1), alignment: .bottom)
    }
}
