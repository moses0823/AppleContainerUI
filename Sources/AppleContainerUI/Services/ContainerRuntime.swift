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
            let status = try run(["system", "status"])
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
            containers = try decode([ContainerRecord].self, arguments: ["list", "--all", "--format", "json"]).map {
                let name = $0.id
                let image = $0.configuration.image.reference
                    .replacingOccurrences(of: "docker.io/library/", with: "")
                return ContainerItem(
                    id: $0.id,
                    name: name,
                    image: image,
                    isRunning: $0.status.state.lowercased() == "running",
                    ports: "-"
                )
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        do {
            let records = try decode([ImageRecord].self, arguments: ["image", "list", "--format", "json"])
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
            let records = try decode([NetworkRecord].self, arguments: ["network", "list", "--format", "json"])
            networks = records.map {
                NetworkItem(name: $0.configuration.name)
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        do {
            volumes = try decode([VolumeRecord].self, arguments: ["volume", "list", "--format", "json"]).map {
                let name = $0.name ?? $0.id ?? "Unnamed"
                return VolumeItem(name: name, size: $0.size ?? "-", attachedTo: $0.mountedTo?.joined(separator: ", ") ?? "-")
            }
        } catch {
            // Volume data is optional on runtimes that do not expose this subcommand.
            volumes = []
        }

        isLoading = false
    }

    func start() async {
        do {
            _ = try run(["system", "start"])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stopRuntime() async {
        do {
            _ = try run(["system", "stop"])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggle(_ container: ContainerItem) async {
        do {
            let action = container.isRunning ? "stop" : "start"
            _ = try run([action, container.id])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createContainer(name: String, image: String, publishPort: String?) async {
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

        do {
            _ = try run(arguments)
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
            _ = try run(["image", "pull", trimmedReference])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ container: ContainerItem) async {
        do {
            _ = try run(["delete", "--force", container.id])
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func logs(for container: ContainerItem) async -> String {
        do {
            return try run(["logs", "-n", "500", container.id])
        } catch {
            return error.localizedDescription
        }
    }

    func execute(_ arguments: [String]) -> String {
        do {
            return try run(arguments)
        } catch {
            errorMessage = error.localizedDescription
            return ""
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, arguments: [String]) throws -> T {
        let output = try run(arguments)
        guard let data = output.data(using: .utf8) else { throw ContainerRuntimeError.invalidOutput }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ContainerRuntimeError.executionFailed(error.localizedDescription)
        }
    }

    private func run(_ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/local/bin/container")
        process.arguments = arguments

        let output = Pipe()
        let errorOutput = Pipe()
        process.standardOutput = output
        process.standardError = errorOutput

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw ContainerRuntimeError.executionFailed(error.localizedDescription)
        }

        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorOutput.fileHandleForReading.readDataToEndOfFile()
        let outputText = String(data: outputData, encoding: .utf8) ?? ""
        let errorText = String(data: errorData, encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            throw ContainerRuntimeError.executionFailed(errorText.isEmpty ? "container command failed" : errorText)
        }
        return outputText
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
