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
    #expect(destinations.count == 9)
    #expect(Set(destinations.map(\.id)).count == destinations.count)
}

@Test func releaseVersionsCompareNumerically() {
    #expect(ReleaseVersion.isNewer("v1.10.0", than: "1.9.9") == true)
    #expect(ReleaseVersion.isNewer("v1.0.0", than: "1.0") == false)
    #expect(ReleaseVersion.isNewer("latest", than: "1.0") == nil)
}

@Test func appLanguagesResolveLocalizedStrings() {
    #expect(AppLanguage.english.localizedString("Overview") == "Overview")
    #expect(AppLanguage.english.localizedString("Open ContainerUI") == "Open ContainerUI")
    #expect(AppLanguage.traditionalChinese.localizedString("About") == "關於")
    #expect(AppLanguage.english.localizedString("Starting") == "Starting")
    #expect(AppLanguage.traditionalChinese.localizedString("Overview") == "總覽")
    #expect(AppLanguage.traditionalChinese.localizedString("Quit ContainerUI") == "結束 ContainerUI")
    #expect(AppLanguage.traditionalChinese.localizedString("Stopping") == "停止中")
    #expect(AppLanguage.traditionalChinese.localizedString("Updates") == "更新")
    #expect(AppLanguage.traditionalChinese.localizedFormat("Version %@", "1.0") == "版本 1.0")
    #expect(
        AppLanguage.traditionalChinese.localizedFormat(
            "CPU limit must be between 1 and %lld.",
            10
        ) == "CPU 上限必須介於 1 到 10 之間。"
    )
}
