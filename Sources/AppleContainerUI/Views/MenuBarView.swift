import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var runtime: ContainerRuntime
    let language: AppLanguage

    @Environment(\.openWindow) private var openWindow

    private var runningContainerCount: Int {
        runtime.containers.filter(\.isRunning).count
    }

    var body: some View {
        Group {
            Label(
                runtime.isConnected ? "Runtime Connected" : "Runtime Unavailable",
                systemImage: runtime.isConnected ? "checkmark.circle.fill" : "exclamationmark.circle"
            )

            Text(
                language.localizedFormat(
                    "%lld of %lld containers running",
                    runningContainerCount,
                    runtime.containers.count
                )
            )

            Divider()

            Button("Open ContainerUI") {
                openWindow(id: AppleContainerUI.mainWindowID)
            }

            Button("Refresh") {
                Task { await runtime.refresh() }
            }

            Divider()

            Button("Quit ContainerUI", systemImage: "power") {
                NSApplication.shared.terminate(nil)
            }
        }
        .task {
            runtime.startPolling()
        }
    }
}
