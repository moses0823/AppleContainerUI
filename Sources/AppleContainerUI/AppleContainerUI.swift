import SwiftUI

@main
struct AppleContainerUI: App {
    var body: some Scene {
        WindowGroup {
            AppRootView()
                .frame(minWidth: 980, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.automatic)
        .defaultSize(width: 1180, height: 760)
    }
}
