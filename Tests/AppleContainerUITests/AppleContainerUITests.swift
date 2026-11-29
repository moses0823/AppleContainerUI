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

@Test func navigationDestinationsHaveUniqueIDs() {
    let destinations = NavigationDestination.allCases
    #expect(destinations.count == 8)
    #expect(Set(destinations.map(\.id)).count == destinations.count)
}

@Test func appLanguagesResolveLocalizedStrings() {
    #expect(AppLanguage.english.localizedString("Overview") == "Overview")
    #expect(AppLanguage.traditionalChinese.localizedString("Overview") == "總覽")
    #expect(
        AppLanguage.traditionalChinese.localizedFormat(
            "CPU limit must be between 1 and %lld.",
            10
        ) == "CPU 上限必須介於 1 到 10 之間。"
    )
}
