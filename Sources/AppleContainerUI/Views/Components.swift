import SwiftUI

struct PageHeader<Actions: View>: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text(subtitle)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            actions
        }
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        Group {
            if #available(macOS 26.0, *) {
                content
                    .padding(padding)
                    .glassEffect(
                        .regular.tint(Color.black.opacity(0.14)),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.035), lineWidth: 0.5)
                    )
            } else {
                content
                    .padding(padding)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.035), lineWidth: 0.5)
                    )
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
            }
        }
    }
}

struct StatusBadge: View {
    let isRunning: Bool
    var runningText: LocalizedStringKey = "Running"
    var stoppedText: LocalizedStringKey = "Stopped"
    var pendingText: LocalizedStringKey? = nil

    private var statusColor: Color {
        if pendingText != nil { return .orange }
        return isRunning ? .green : .secondary
    }

    var body: some View {
        HStack(spacing: 5) {
            if pendingText != nil {
                ProgressView()
                    .controlSize(.mini)
                    .frame(width: 9, height: 9)
            } else {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
            }
            Text(pendingText ?? (isRunning ? runningText : stoppedText))
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(statusColor)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(statusColor.opacity(0.12))
        )
    }
}

struct SectionHeader: View {
    let title: LocalizedStringKey
    var trailing: AnyView?

    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
            Spacer()
            trailing
        }
    }
}
