import Foundation
import SwiftUI

enum ContainerRuntimeError: LocalizedError {
    case executionFailed(String)
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .executionFailed(let message): return message
        case .invalidOutput: return "Apple Container returned invalid JSON."
        }
    }
}

@MainActor
final class ContainerRuntime: ObservableObject {
    @Published var containers: [ContainerItem] = []
    @Published var images: [ImageItem] = []
    @Published var volumes: [VolumeItem] = []
    @Published var networks: [NetworkItem] = []
    @Published var isConnected = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var lastContainerRefresh: Date?
    private var isRefreshingContainers = false
    private var pollingTimer: Timer?
    private var fullRefreshTicks = 0
    private let displayNamesKey = "containerDisplayNames"

    struct ContainerRecord: Decodable {
        struct Configuration: Decodable {
            let image: Image
            let publishedPorts: [PublishedPort]?

            struct Image: Decodable {
                let reference: String
            }

            struct PublishedPort: Decodable {}
        }
        struct Status: Decodable {
            let state: String
        }
        let id: String
        let configuration: Configuration
        let status: Status
    }

    struct ImageRecord: Decodable {
        struct Configuration: Decodable {
            let name: String
        }
        struct Variant: Decodable {
            let size: Int?
        }
        let id: String
        let configuration: Configuration
        let variants: [Variant]?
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
            isConnected = status.contains("status              running")
        } catch {
            isConnected = false
            errorMessage = error.localizedDescription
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
                return ImageItem(repository: repository, tag: tag, imageID: String($0.id.prefix(12)), size: size)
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

        isLoading = false
    }

    func startPolling() {
        guard pollingTimer == nil else { return }
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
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
        Task { await refresh() }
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
                ports: "-"
            )
        }
        lastContainerRefresh = .now
    }

    func rename(_ container: ContainerItem, to displayName: String) async {
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = "Display name cannot be empty."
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
        do {
            _ = try await run(["system", "start"])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stopRuntime() async {
        do {
            _ = try await run(["system", "stop"])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggle(_ container: ContainerItem) async {
        guard let index = containers.firstIndex(where: { $0.id == container.id }) else { return }
        let action = container.isRunning ? "stop" : "start"
        containers[index].isRunning.toggle()

        do {
            _ = try await run([action, container.id])
        } catch {
            errorMessage = error.localizedDescription
        }
        await refreshContainers()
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

    func createContainer(name: String, image: String, publishPort: String?, command: String?) async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedImage = image.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedImage.isEmpty else {
            errorMessage = "Container name and image are required."
            return
        }

        var arguments = ["run", "--detach", "--name", trimmedName]
        if let publishPort, !publishPort.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            arguments += ["--publish", publishPort]
        }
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
            errorMessage = "Image reference is required."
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
        guard let data = output.data(using: .utf8) else { throw ContainerRuntimeError.invalidOutput }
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
}

struct NetworkItem: Identifiable {
    let id = UUID()
    let name: String
}
