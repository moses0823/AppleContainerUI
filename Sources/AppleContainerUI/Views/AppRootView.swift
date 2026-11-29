import SwiftUI

struct AppRootView: View {
    @State private var destination: NavigationDestination = .overview
    @ObservedObject var runtime: ContainerRuntime
    @AppStorage("appLanguage") private var languageIdentifier = AppLanguage.system.rawValue

    private var appLanguage: AppLanguage {
        AppLanguage(rawValue: languageIdentifier) ?? .system
    }

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $destination, runtime: runtime)
        } detail: {
            VStack(spacing: 0) {
                if destination == .terminal {
                    TerminalView(runtime: runtime)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.clear)
                } else {
                    ScrollView {
                        switch destination {
                        case .overview:
                            OverviewView(runtime: runtime, openContainers: { destination = .containers })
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
                        case .about:
                            AboutView()
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .background(.clear)
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 235, max: 260)
        .navigationSplitViewStyle(.balanced)
        .padding(.top, 36)
        .background(.regularMaterial)
        .preferredColorScheme(.dark)
        .task {
            runtime.setLanguage(appLanguage)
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
        .environment(\.locale, appLanguage.locale)
        .onChange(of: languageIdentifier) { identifier in
            runtime.setLanguage(AppLanguage(rawValue: identifier) ?? .system)
        }
    }
}

struct SidebarView: View {
    @Binding var selection: NavigationDestination
    @ObservedObject var runtime: ContainerRuntime

    var body: some View {
        List(selection: $selection) {
            ForEach(["Workspace", "Tools", "Preferences"], id: \.self) { section in
                Section {
                    ForEach(NavigationDestination.allCases.filter { $0.section == section }) { item in
                        Label(LocalizedStringKey(item.rawValue), systemImage: item.systemImage)
                            .tag(item)
                    }
                } header: {
                    Text(LocalizedStringKey(section))
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(.ultraThinMaterial)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 9) {
                Circle()
                    .fill(runtime.isConnected ? .green : .secondary)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Container")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(runtime.isConnected
                         ? LocalizedStringKey("Runtime Connected")
                         : LocalizedStringKey("Runtime Unavailable"))
                        .font(.caption.weight(.semibold))
                }
                Spacer()
            }
            .padding(12)
            .background {
                if #available(macOS 26.0, *) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.clear)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.ultraThinMaterial)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
    }
}
