import Foundation
import SwiftUI

enum ContainerRuntimeError: LocalizedError {
    case executionFailed(String)
    case invalidOutput(String)

    var errorDescription: String? {
        switch self {
        case .executionFailed(let message): return message
        case .invalidOutput(let message): return message
        }
    }
}

@MainActor
final class ContainerRuntime: ObservableObject {
    @Published var containers: [ContainerItem] = []
    @Published var images: [ImageItem] = []
    @Published var volumes: [VolumeItem] = []
    @Published var networks: [NetworkItem] = []
    @Published var pendingContainerOperations: [String: PendingContainerOperation] = [:]
    @Published var resources = RuntimeResources(
        cpuUsagePercent: nil,
        memoryUsageBytes: 0,
        memoryLimitBytes: 0,
        containerStorageBytes: 0,
        imageStorageBytes: 0,
        volumeStorageBytes: 0
    )
    @Published var isConnected = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var lastContainerRefresh: Date?
    private var appLanguage = AppLanguage.system
    private var isRefreshingContainers = false
    private var isStartingRuntime = false
    private var lastConnectionError: String?
    private var containerOperationTimeoutTasks: [String: Task<Void, Never>] = [:]
    private var pollingTimer: Timer?
    private var fullRefreshTicks = 0
    private let displayNamesKey = "containerDisplayNames"

    func setLanguage(_ language: AppLanguage) {
        appLanguage = language
    }

    func localizedString(_ key: String) -> String {
        appLanguage.localizedString(key)
    }

    struct ContainerRecord: Decodable {
        struct Configuration: Decodable {
            let image: Image
            let publishedPorts: [PublishedPort]?
            let creationDate: String?

            struct Image: Decodable {
                let reference: String
            }

            struct PublishedPort: Decodable {}
        }
        struct Status: Decodable {
            let state: String
            let startedDate: String?
        }
        let id: String
        let configuration: Configuration
        let status: Status
    }

    struct ImageRecord: Decodable {
        struct Configuration: Decodable {
            let name: String
            let creationDate: String?
        }
        struct Variant: Decodable {
            let size: Int?
        }
        let id: String
        let configuration: Configuration
        let variants: [Variant]?
    }

    struct StatsRecord: Decodable {
        let cpuUtilization: Double?
        let memoryUsageBytes: Int64
        let memoryLimitBytes: Int64
    }

    struct DiskUsageRecord: Decodable {
        struct Category: Decodable {
            let sizeInBytes: Int64
        }
        let containers: Category
        let images: Category
        let volumes: Category
    }

    struct NetworkRecord: Decodable {
        struct Configuration: Decodable {
            let name: String
        }
        let id: String
        let configuration: Configuration
    }

    struct VolumeRecord: Decodable {
        let id: String?
        let name: String?
        let size: String?
        let mountedTo: [String]?
    }

    func refresh() async {
        isLoading = true
        errorMessage = nil

        do {
            let status = try await run(["system", "status"])
            lastConnectionError = nil
            isConnected = status.contains("status              running")
        } catch {
            isConnected = false
            reportConnectionError(error)
        }

        guard isConnected else {
            isLoading = false
            containers = []
            images = []
            volumes = []
            networks = []
            return
        }

        do {
            try await loadContainers()
        } catch {
            errorMessage = error.localizedDescription
        }

        do {
            let records = try await decode([ImageRecord].self, arguments: ["image", "list", "--format", "json"])
            images = records.map {
                let nameParts = $0.configuration.name.split(separator: ":")
                let repository = nameParts.first.map(String.init) ?? $0.configuration.name
                let tag = nameParts.count > 1 ? nameParts.last.map(String.init) ?? "latest" : "latest"
                let size = $0.variants?.compactMap(\.size).max().map(formatBytes) ?? "-"
                return ImageItem(
                    repository: repository,
                    tag: tag,
                    imageID: String($0.id.prefix(12)),
                    size: size,
                    createdAt: parseDate($0.configuration.creationDate)
                )
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        do {
            let records = try await decode([NetworkRecord].self, arguments: ["network", "list", "--format", "json"])
            networks = records.map {
                NetworkItem(name: $0.configuration.name)
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        do {
            volumes = try await decode([VolumeRecord].self, arguments: ["volume", "list", "--format", "json"]).map {
                let name = $0.name ?? $0.id ?? "Unnamed"
                return VolumeItem(name: name, size: $0.size ?? "-", attachedTo: $0.mountedTo?.joined(separator: ", ") ?? "-")
            }
        } catch {
            // Volume data is optional on runtimes that do not expose this subcommand.
            volumes = []
        }

        do {
            let stats = try await decode([StatsRecord].self, arguments: ["stats", "--no-stream", "--format", "json"])
            let diskUsage = try await decode(DiskUsageRecord.self, arguments: ["system", "df", "--format", "json"])
            resources = RuntimeResources(
                cpuUsagePercent: stats.isEmpty ? nil : stats.compactMap(\.cpuUtilization).reduce(0, +),
                memoryUsageBytes: stats.reduce(Int64.zero) { $0 + $1.memoryUsageBytes },
                memoryLimitBytes: stats.reduce(Int64.zero) { $0 + $1.memoryLimitBytes },
                containerStorageBytes: diskUsage.containers.sizeInBytes,
                imageStorageBytes: diskUsage.images.sizeInBytes,
                volumeStorageBytes: diskUsage.volumes.sizeInBytes
            )
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    var recentActivity: [RuntimeActivity] {
        let containerEvents = containers.flatMap { container -> [RuntimeActivity] in
            var events: [RuntimeActivity] = []
            if let createdAt = container.createdAt {
                events.append(RuntimeActivity(
                    id: "\(container.id)-created",
                    icon: "shippingbox",
                    title: appLanguage.localizedFormat("%@ created", container.name),
                    date: createdAt
                ))
            }
            if let lastStartedAt = container.lastStartedAt {
                events.append(RuntimeActivity(
                    id: "\(container.id)-started",
                    icon: container.isRunning ? "play.fill" : "clock.arrow.circlepath",
                    title: appLanguage.localizedFormat(
                        container.isRunning ? "%@ started" : "%@ last started",
                        container.name
                    ),
                    date: lastStartedAt
                ))
            }
            return events
        }
        let imageEvents = images.compactMap { image -> RuntimeActivity? in
            guard let createdAt = image.createdAt else { return nil }
            return RuntimeActivity(
                id: "image-\(image.imageID)",
                icon: "square.stack",
                title: appLanguage.localizedFormat(
                    "%@: %@ image created",
                    image.repository,
                    image.tag
                ),
                date: createdAt
            )
        }
        return (containerEvents + imageEvents)
            .sorted { $0.date > $1.date }
            .prefix(5)
            .map { $0 }
    }

    func startPolling() {
        guard pollingTimer == nil else { return }
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard !self.isStartingRuntime else { return }
                if self.isConnected {
                    await self.refreshContainers()
                    self.fullRefreshTicks += 1
                    if self.fullRefreshTicks >= 10 {
                        await self.refresh()
                        self.fullRefreshTicks = 0
                    }
                } else {
                    await self.refresh()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollingTimer = timer
        Task { await start() }
    }

    func stopPolling() {
        pollingTimer?.invalidate()
        pollingTimer = nil
    }

    func refreshContainers() async {
        guard isConnected, !isRefreshingContainers else { return }
        isRefreshingContainers = true
        defer { isRefreshingContainers = false }
        do {
            try await loadContainers()
        } catch {
            errorMessage = error.localizedDescription
            isConnected = false
        }
    }

    private func loadContainers() async throws {
        let records = try await decode(
            [ContainerRecord].self,
            arguments: ["list", "--all", "--format", "json"]
        )
        let displayNames = UserDefaults.standard.dictionary(forKey: displayNamesKey) as? [String: String] ?? [:]
        containers = records.map {
            let image = $0.configuration.image.reference
                .replacingOccurrences(of: "docker.io/library/", with: "")
            return ContainerItem(
                id: $0.id,
                name: displayNames[$0.id] ?? $0.id,
                image: image,
                isRunning: $0.status.state.lowercased() == "running",
                ports: "-",
                createdAt: parseDate($0.configuration.creationDate),
                lastStartedAt: parseDate($0.status.startedDate)
            )
        }
        let operations = pendingContainerOperations
        for (containerID, operation) in operations {
            guard let container = containers.first(where: { $0.id == containerID }) else {
                completeContainerOperation(containerID, operationID: operation.id)
                continue
            }
            if container.isRunning == operation.desiredIsRunning {
                completeContainerOperation(containerID, operationID: operation.id)
            }
        }
        lastContainerRefresh = .now
    }

    func rename(_ container: ContainerItem, to displayName: String) async {
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = appLanguage.localizedString("Display name cannot be empty.")
            return
        }
        var displayNames = UserDefaults.standard.dictionary(forKey: displayNamesKey) as? [String: String] ?? [:]
        if trimmedName == container.id {
            displayNames.removeValue(forKey: container.id)
        } else {
            displayNames[container.id] = trimmedName
        }
        UserDefaults.standard.set(displayNames, forKey: displayNamesKey)
        await refreshContainers()
    }

    func start() async {
        guard !isStartingRuntime else { return }
        isStartingRuntime = true
        defer { isStartingRuntime = false }

        await refresh()
        guard !isConnected else { return }

        do {
            _ = try await run(["system", "start"])
            await refresh()
        } catch {
            reportConnectionError(error)
        }
    }

    private func reportConnectionError(_ error: Error) {
        let message = error.localizedDescription
        guard lastConnectionError != message else { return }
        lastConnectionError = message
        errorMessage = message
    }

    func toggle(_ container: ContainerItem) async {
        guard pendingContainerOperations[container.id] == nil,
              let currentContainer = containers.first(where: { $0.id == container.id }) else {
            return
        }
        let kind: ContainerOperationKind = currentContainer.isRunning ? .stopping : .starting
        let operation = PendingContainerOperation(id: UUID(), kind: kind)
        pendingContainerOperations[container.id] = operation
        containerOperationTimeoutTasks[container.id] = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 15_000_000_000)
            } catch {
                return
            }
            guard let self,
                  self.pendingContainerOperations[container.id]?.id == operation.id else {
                return
            }
            while self.isRefreshingContainers {
                do {
                    try await Task.sleep(nanoseconds: 100_000_000)
                } catch {
                    return
                }
            }
            await self.refreshContainers()
            self.completeContainerOperation(container.id, operationID: operation.id)
        }

        do {
            _ = try await run([kind == .stopping ? "stop" : "start", container.id])
        } catch {
            errorMessage = error.localizedDescription
            completeContainerOperation(container.id, operationID: operation.id)
        }
        await refreshContainers()
    }

    private func completeContainerOperation(_ containerID: String, operationID: UUID) {
        guard pendingContainerOperations[containerID]?.id == operationID else { return }
        pendingContainerOperations.removeValue(forKey: containerID)
        containerOperationTimeoutTasks.removeValue(forKey: containerID)?.cancel()
    }

    func executeInContainer(_ containerID: String, arguments: [String]) async -> String {
        do {
            var execArguments = ["exec", "-i", containerID]
            execArguments.append(contentsOf: arguments)
            return try await run(execArguments)
        } catch {
            errorMessage = error.localizedDescription
            return ""
        }
    }

    func createContainer(
        name: String,
        image: String,
        publishPort: String?,
        cpus: Int,
        memoryGiB: Int,
        command: String?
    ) async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedImage = image.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedImage.isEmpty else {
            errorMessage = appLanguage.localizedString("Container name and image are required.")
            return
        }
        guard (1...HostResourceLimits.cpuCount).contains(cpus) else {
            errorMessage = appLanguage.localizedFormat(
                "CPU limit must be between 1 and %lld.",
                HostResourceLimits.cpuCount
            )
            return
        }
        guard (1...HostResourceLimits.memoryGiB).contains(memoryGiB) else {
            errorMessage = appLanguage.localizedFormat(
                "Memory limit must be between 1 and %lld GiB.",
                HostResourceLimits.memoryGiB
            )
            return
        }

        var arguments = ["run", "--detach", "--name", trimmedName]
        if let publishPort, !publishPort.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            arguments += ["--publish", publishPort]
        }
        arguments += ["--cpus", String(cpus)]
        arguments += ["--memory", "\(memoryGiB)G"]
        arguments.append(trimmedImage)
        if let command {
            let trimmedCommand = command.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedCommand.isEmpty {
                arguments += trimmedCommand.split(whereSeparator: \.isWhitespace).map(String.init)
            }
        }

        do {
            _ = try await run(arguments)
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pullImage(_ reference: String) async {
        let trimmedReference = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedReference.isEmpty else {
            errorMessage = appLanguage.localizedString("Image reference is required.")
            return
        }
        do {
            _ = try await run(["image", "pull", trimmedReference])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ container: ContainerItem) async {
        do {
            _ = try await run(["delete", "--force", container.id])
            await refreshContainers()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func logs(for container: ContainerItem) async -> String {
        do {
            return try await run(["logs", "-n", "500", container.id])
        } catch {
            return error.localizedDescription
        }
    }

    func execute(_ arguments: [String]) async -> String {
        do {
            return try await run(arguments)
        } catch {
            errorMessage = error.localizedDescription
            return ""
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, arguments: [String]) async throws -> T {
        let output = try await run(arguments)
        guard let data = output.data(using: .utf8) else {
            throw ContainerRuntimeError.invalidOutput(
                appLanguage.localizedString("Apple Container returned invalid JSON.")
            )
        }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ContainerRuntimeError.executionFailed(error.localizedDescription)
        }
    }

    private func run(_ arguments: [String]) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/local/bin/container")
            process.arguments = arguments

            let output = Pipe()
            process.standardOutput = output
            process.standardError = output

            do {
                try process.run()
                let outputData = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                let outputText = String(data: outputData, encoding: .utf8) ?? ""

                guard process.terminationStatus == 0 else {
                    throw ContainerRuntimeError.executionFailed(
                        outputText.isEmpty ? "container command failed" : outputText
                    )
                }
                return outputText
            } catch let error as ContainerRuntimeError {
                throw error
            } catch {
                throw ContainerRuntimeError.executionFailed(error.localizedDescription)
            }
        }.value
    }

    private func formatBytes(_ bytes: Int) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var value = Double(bytes)
        var unit = 0
        while value >= 1000 && unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        return String(format: unit == 0 ? "%.0f %@" : "%.1f %@", value, units[unit])
    }

    private func parseDate(_ value: String?) -> Date? {
        guard let value else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }
}

struct NetworkItem: Identifiable {
    let id = UUID()
    let name: String
}
