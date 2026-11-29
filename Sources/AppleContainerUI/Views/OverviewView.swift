
import SwiftUI

// MARK: - Overview

struct OverviewView: View {
    @ObservedObject var runtime: ContainerRuntime
    let openContainers: () -> Void

    private var containers: [ContainerItem] {
        runtime.containers
    }

    private var runningCount: Int {
        containers.filter(\.isRunning).count
    }

    private var stoppedCount: Int {
        containers.count - runningCount
    }

    private var cpuUsage: Double? {
        runtime.resources.cpuUsagePercent.map {
            min(max($0 / 100, 0), 1)
        }
    }

    private var memoryUsage: Double? {
        guard runtime.resources.memoryLimitBytes > 0 else {
            return nil
        }

        return min(
            max(
                Double(runtime.resources.memoryUsageBytes)
                    / Double(runtime.resources.memoryLimitBytes),
                0
            ),
            1
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header

                statistics

                mainContent

                recentActivity
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: 1200)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Overview")
                    .font(.system(size: 28, weight: .bold))

                Text("Manage your Apple Container environment.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: openContainers) {
                Label("New Container", systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    // MARK: - Statistics

    private var statistics: some View {
        LazyVGrid(
            columns: Array(
                repeating: GridItem(.flexible(), spacing: 14),
                count: 4
            ),
            spacing: 14
        ) {
            StatCard(
                title: "Containers",
                value: "\(containers.count)",
                subtitle: "Total environments",
                icon: "shippingbox",
                color: .blue
            )

            StatCard(
                title: "Running",
                value: "\(runningCount)",
                subtitle: "\(stoppedCount) stopped",
                icon: "play.circle",
                color: .green
            )

            StatCard(
                title: "Images",
                value: "\(runtime.images.count)",
                subtitle: "Local images",
                icon: "square.stack.3d.up",
                color: .purple
            )

            StatCard(
                title: "Volumes",
                value: "\(runtime.volumes.count)",
                subtitle: "Persistent storage",
                icon: "externaldrive",
                color: .orange
            )
        }
    }

    // MARK: - Main Content

    private var mainContent: some View {
        HStack(alignment: .top, spacing: 16) {
            containerActivity
                .frame(maxWidth: .infinity)

            systemResources
                .frame(width: 310)
        }
    }

    // MARK: - Container Activity

    private var containerActivity: some View {
        GlassCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                sectionHeader(
                    title: "Container Activity",
                    subtitle: "Your recent environments"
                ) {
                    Button("View All", action: openContainers)
                        .buttonStyle(.borderless)
                        .font(.caption.weight(.semibold))
                }
                .padding(18)

                Rectangle()
                    .fill(Color.white.opacity(0.045))
                    .frame(height: 1)
                    .padding(.horizontal, 18)

                if containers.isEmpty {
                    emptyState(
                        icon: "shippingbox",
                        title: "No Containers",
                        description: "Create your first container to get started."
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 220)
                } else {
                    VStack(spacing: 0) {
                        ForEach(
                            Array(containers.prefix(5).enumerated()),
                            id: \.element.id
                        ) { index, container in
                            ContainerRow(
                                container: container,
                                operation: runtime.pendingContainerOperations[container.id]
                            )

                            if index < min(containers.count, 5) - 1 {
                                Rectangle()
                                    .fill(Color.white.opacity(0.04))
                                    .frame(height: 1)
                                    .padding(.leading, 52)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - System Resources

    private var systemResources: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 20) {
                sectionHeader(
                    title: "System Resources",
                    subtitle: "Runtime utilization"
                ) {
                    Circle()
                        .fill(.green)
                        .frame(width: 7, height: 7)
                }

                ResourceMeter(
                    title: "CPU Usage",
                    value: runtime.resources.cpuUsagePercent.map {
                        String(format: "%.1f%%", $0)
                    } ?? "Unavailable",
                    fraction: cpuUsage,
                    color: .blue
                )

                ResourceMeter(
                    title: "Memory Usage",
                    value: runtime.resources.memoryLimitBytes > 0
                        ? "\(formatBytes(runtime.resources.memoryUsageBytes)) / \(formatBytes(runtime.resources.memoryLimitBytes))"
                        : "Unavailable",
                    fraction: memoryUsage,
                    color: .green
                )

                Rectangle()
                    .fill(Color.white.opacity(0.045))
                    .frame(height: 1)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Runtime Storage")
                        .font(.subheadline.weight(.semibold))

                    StorageRow(
                        title: "Containers",
                        value: formatBytes(
                            runtime.resources.containerStorageBytes
                        ),
                        icon: "shippingbox"
                    )

                    StorageRow(
                        title: "Images",
                        value: formatBytes(
                            runtime.resources.imageStorageBytes
                        ),
                        icon: "square.stack.3d.up"
                    )

                    StorageRow(
                        title: "Volumes",
                        value: formatBytes(
                            runtime.resources.volumeStorageBytes
                        ),
                        icon: "externaldrive"
                    )
                }
            }
        }
    }

    // MARK: - Recent Activity

    private var recentActivity: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                sectionHeader(
                    title: "Recent Activity",
                    subtitle: "Latest runtime events"
                ) {
                    Text("\(runtime.recentActivity.count) events")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if runtime.recentActivity.isEmpty {
                    Text("No recent container or image activity.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                } else {
                    VStack(spacing: 0) {
                        ForEach(runtime.recentActivity.prefix(5)) { activity in
                            ActivityRow(activity: activity)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Components

    private func sectionHeader<Accessory: View>(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            accessory()
        }
    }

    private func emptyState(
        icon: String,
        title: LocalizedStringKey,
        description: LocalizedStringKey
    ) -> some View {
        VStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundStyle(.tertiary)

            Text(title)
                .font(.headline)

            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Statistics Card

struct StatCard: View {
    let title: LocalizedStringKey
    let value: String
    let subtitle: LocalizedStringKey
    let icon: String
    let color: Color

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(color)
                        .frame(width: 34, height: 34)
                        .background(color.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    Spacer()
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(value)
                        .font(.system(size: 29, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())

                    Text(title)
                        .font(.subheadline.weight(.medium))

                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Container Row

struct ContainerRow: View {
    let container: ContainerItem
    let operation: PendingContainerOperation?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "shippingbox")
                .font(.system(size: 17))
                .foregroundStyle(.secondary)
                .frame(width: 36, height: 36)
                .background(.quaternary.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(container.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)

                Text(container.image)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            StatusBadge(
                isRunning: container.isRunning,
                pendingText: operation.map { LocalizedStringKey($0.statusKey) }
            )
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

// MARK: - Resource Meter

struct ResourceMeter: View {
    let title: LocalizedStringKey
    let value: String
    let fraction: Double?
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(title)
                    .font(.caption.weight(.medium))

                Spacer()

                Text(value)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            if let fraction {
                ProgressView(value: fraction)
                    .tint(color)
                    .scaleEffect(x: 1, y: 1.15, anchor: .center)
            } else {
                ProgressView(value: 0)
                    .tint(.secondary)
                    .opacity(0.35)
            }
        }
    }
}

// MARK: - Storage Row

struct StorageRow: View {
    let title: LocalizedStringKey
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 18)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.caption.weight(.medium))
                .monospacedDigit()
        }
    }
}

// MARK: - Activity Row

struct ActivityRow: View {
    let activity: RuntimeActivity

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: activity.icon)
                .font(.system(size: 14))
                .foregroundStyle(.green)
                .frame(width: 30, height: 30)
                .background(.green.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 9))

            Text(activity.title)
                .font(.caption.weight(.medium))
                .lineLimit(1)

            Spacer()

            Text(activity.date, style: .relative)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 5)
    }
}

// MARK: - Utilities

private func formatBytes(_ value: Int64) -> String {
    ByteCountFormatter.string(
        fromByteCount: value,
        countStyle: .memory
    )
}
