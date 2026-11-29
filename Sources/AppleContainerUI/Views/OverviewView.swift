import SwiftUI

struct OverviewView: View {
    let containers: [ContainerItem]
    let openContainers: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            PageHeader(title: "Overview", subtitle: "Manage your Apple Container environment.") {
                Button(action: openContainers) {
                    Label("New Container", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 4), spacing: 14) {
                StatCard(title: "Total Containers", value: "\(containers.count)", note: "All environments")
                StatCard(title: "Running", value: "\(containers.filter(\.isRunning).count)", note: "Currently active", valueColor: .green)
                StatCard(title: "Images", value: "8", note: "Local images")
                StatCard(title: "Volumes", value: "3", note: "Persistent storage")
            }

            HStack(alignment: .top, spacing: 16) {
                GlassCard(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text("Container Activity").font(.headline)
                            Spacer()
                            Button("View All", action: openContainers)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                        .padding(17)

                        ContainerActivityTable(containers: Array(containers.prefix(3)))
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Text("System Resources").font(.headline)
                            Spacer()
                            Text("Sample data").font(.caption).foregroundStyle(.secondary)
                        }
                        ResourceRow(title: "CPU Usage", detail: "24%", fraction: 0.24)
                        ResourceRow(title: "Memory Usage", detail: "3.2 GB / 8 GB", fraction: 0.40)
                        ResourceRow(title: "Storage", detail: "18 GB / 100 GB", fraction: 0.18)
                    }
                }
                .frame(width: 330)
            }

            GlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Recent Activity").font(.headline)
                    ActivityRow(icon: "play.fill", text: "nginx-web started", time: "2 minutes ago")
                    ActivityRow(icon: "arrow.clockwise", text: "postgres-db restarted", time: "15 minutes ago")
                    ActivityRow(icon: "arrow.down.circle.fill", text: "nginx:latest image pulled", time: "1 hour ago")
                }
            }
        }
        .padding(28)
    }
}

struct PageHeader<Actions: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 26, weight: .bold, design: .rounded))
                Text(subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            actions
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let note: String
    var valueColor: Color = .primary

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(valueColor)
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct ResourceRow: View {
    let title: String
    let detail: String
    let fraction: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.caption)
                Spacer()
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            ProgressView(value: fraction)
                .tint(.accentColor)
        }
    }
}

struct ContainerActivityTable: View {
    let containers: [ContainerItem]

    var body: some View {
        Table(containers) {
            TableColumn("Name") { item in
                Label(item.name, systemImage: "shippingbox")
                    .fontWeight(.semibold)
            }
            TableColumn("Image") { item in
                Text(item.image).foregroundStyle(.secondary)
            }
            TableColumn("Status") { item in
                StatusBadge(isRunning: item.isRunning)
            }
        }
        .frame(height: CGFloat(containers.count * 48 + 34))
    }
}

struct ActivityRow: View {
    let icon: String
    let text: String
    let time: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(.green)
                .frame(width: 18)
            Text(text)
            Text("·")
                .foregroundStyle(.tertiary)
            Text(time)
                .foregroundStyle(.secondary)
        }
        .font(.caption)
        .padding(.vertical, 3)
    }
}
