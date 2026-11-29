import Foundation

enum HostResourceLimits {
    static var cpuCount: Int {
        max(1, ProcessInfo.processInfo.activeProcessorCount)
    }

    static var memoryGiB: Int {
        let gibibyte: UInt64 = 1_073_741_824
        return max(1, Int(ProcessInfo.processInfo.physicalMemory / gibibyte))
    }
}

struct ContainerItem: Identifiable, Equatable {
    var id: String
    var name: String
    var image: String
    var isRunning: Bool
    var ports: String
    var createdAt: Date?
    var lastStartedAt: Date?

    init(
        id: String? = nil,
        name: String,
        image: String,
        isRunning: Bool,
        ports: String,
        createdAt: Date? = nil,
        lastStartedAt: Date? = nil
    ) {
        self.id = id ?? name
        self.name = name
        self.image = image
        self.isRunning = isRunning
        self.ports = ports
        self.createdAt = createdAt
        self.lastStartedAt = lastStartedAt
    }
}

enum ContainerOperationKind: Equatable {
    case starting
    case stopping

    var desiredIsRunning: Bool {
        self == .starting
    }

    var statusKey: String {
        switch self {
        case .starting: "Starting"
        case .stopping: "Stopping"
        }
    }
}

struct PendingContainerOperation: Equatable {
    let id: UUID
    let kind: ContainerOperationKind

    var desiredIsRunning: Bool { kind.desiredIsRunning }
    var statusKey: String { kind.statusKey }
}

struct ImageItem: Identifiable {
    let id = UUID()
    let repository: String
    let tag: String
    let imageID: String
    let size: String
    var createdAt: Date? = nil
}

struct VolumeItem: Identifiable {
    let id = UUID()
    let name: String
    let size: String
    let attachedTo: String
}

struct RuntimeResources {
    var cpuUsagePercent: Double?
    var memoryUsageBytes: Int64
    var memoryLimitBytes: Int64
    var containerStorageBytes: Int64
    var imageStorageBytes: Int64
    var volumeStorageBytes: Int64
}

struct RuntimeActivity: Identifiable {
    let id: String
    let icon: String
    let title: String
    let date: Date
}

enum NavigationDestination: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case containers = "Containers"
    case images = "Images"
    case volumes = "Volumes"
    case networks = "Networks"
    case logs = "Logs"
    case terminal = "Terminal"
    case settings = "Settings"
    case about = "About"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .overview: "rectangle.grid.2x2"
        case .containers: "shippingbox"
        case .images: "square.stack"
        case .volumes: "externaldrive"
        case .networks: "network"
        case .logs: "text.alignleft"
        case .terminal: "terminal"
        case .settings: "gearshape"
        case .about: "info.circle"
        }
    }

    var section: String {
        switch self {
        case .overview, .containers, .images, .volumes, .networks:
            "Workspace"
        case .logs, .terminal:
            "Tools"
        case .settings, .about:
            "Preferences"
        }
    }
}
