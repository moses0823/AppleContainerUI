import SwiftUI

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
    }
}

struct StatusBadge: View {
    let isRunning: Bool
    var runningText = "Running"
    var stoppedText = "Stopped"

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(isRunning ? Color.green : Color.secondary)
                .frame(width: 7, height: 7)
            Text(isRunning ? runningText : stoppedText)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(isRunning ? Color.green : Color.secondary)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(isRunning ? Color.green.opacity(0.12) : Color.secondary.opacity(0.10))
        )
    }
}

struct SectionHeader: View {
    let title: String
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
