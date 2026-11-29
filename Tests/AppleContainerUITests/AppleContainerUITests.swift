import Foundation
import Testing
@testable import AppleContainerUI

@Test func containerStatusCanBeToggled() {
    var container = ContainerItem(
        name: "nginx-web",
        image: "nginx:latest",
        isRunning: false,
        ports: "-"
    )
    container.isRunning.toggle()
    #expect(container.isRunning)
}

@Test func containerOperationReportsPendingState() {
    let starting = PendingContainerOperation(id: UUID(), kind: .starting)
    let stopping = PendingContainerOperation(id: UUID(), kind: .stopping)

    #expect(starting.desiredIsRunning)
    #expect(starting.statusKey == "Starting")
    #expect(!stopping.desiredIsRunning)
    #expect(stopping.statusKey == "Stopping")
}

@Test func navigationDestinationsHaveUniqueIDs() {
    let destinations = NavigationDestination.allCases
    #expect(destinations.count == 8)
    #expect(Set(destinations.map(\.id)).count == destinations.count)
}

@Test func appLanguagesResolveLocalizedStrings() {
    #expect(AppLanguage.english.localizedString("Overview") == "Overview")
    #expect(AppLanguage.english.localizedString("Open ContainerUI") == "Open ContainerUI")
    #expect(AppLanguage.english.localizedString("Starting") == "Starting")
    #expect(AppLanguage.traditionalChinese.localizedString("Overview") == "總覽")
    #expect(AppLanguage.traditionalChinese.localizedString("Quit ContainerUI") == "結束 ContainerUI")
    #expect(AppLanguage.traditionalChinese.localizedString("Stopping") == "停止中")
    #expect(
        AppLanguage.traditionalChinese.localizedFormat(
            "CPU limit must be between 1 and %lld.",
            10
        ) == "CPU 上限必須介於 1 到 10 之間。"
    )
}
