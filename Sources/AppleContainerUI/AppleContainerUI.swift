import AppKit
import SwiftUI

@main
struct AppleContainerUI: App {
    static let mainWindowID = "main"

    @StateObject private var runtime = ContainerRuntime()
    @AppStorage("appLanguage") private var languageIdentifier = AppLanguage.system.rawValue

    private var appLanguage: AppLanguage {
        AppLanguage(rawValue: languageIdentifier) ?? .system
    }

    private var menuBarLogo: Image {
        guard let url = Bundle.main.url(
            forResource: "container-logo-flat-white",
            withExtension: "pdf"
        ), let image = NSImage(contentsOf: url) else {
            NSLog("Unable to load the ContainerUI menu bar logo from the app bundle.")
            return Image(systemName: "shippingbox.fill")
        }
        image.size = NSSize(width: 30, height: 30)
        image.isTemplate = true
        return Image(nsImage: image)
    }

    var body: some Scene {
        WindowGroup(id: Self.mainWindowID) {
            AppRootView(runtime: runtime)
                .frame(minWidth: 980, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.automatic)
        .defaultSize(width: 1180, height: 760)

        MenuBarExtra {
            MenuBarView(runtime: runtime, language: appLanguage)
                .environment(\.locale, appLanguage.locale)
        } label: {
            menuBarLogo
                .renderingMode(.template)
                .frame(width: 30, height: 30)
                .accessibilityLabel("ContainerUI")
        }
        .menuBarExtraStyle(.menu)
    }
}
