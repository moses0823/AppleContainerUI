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
