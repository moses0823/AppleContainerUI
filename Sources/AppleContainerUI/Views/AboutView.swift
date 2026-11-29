import AppKit
import SwiftUI

struct AboutView: View {
    private let repositoryURL = URL(string: "https://github.com/moses0823/AppleContainerUI")!
    private let issueURL = URL(string: "https://github.com/moses0823/AppleContainerUI/issues/new")!

    private var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? "AppleContainerUI"
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "Unknown"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(title: "About", subtitle: "Application information and credits.") {}

            GlassCard {
                VStack(spacing: 20) {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)

                    VStack(spacing: 5) {
                        Text(appName)
                            .font(.title2.weight(.semibold))
                        Text("Version \(appVersion)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.06))
                        .frame(height: 1)

                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("GitHub Page")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Link(
                                destination: repositoryURL,
                                label: {
                                    Label(
                                        repositoryURL.absoluteString,
                                        systemImage: "arrow.up.right.square"
                                    )
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                }
                            )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Bug Reports & Suggestions")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Link(
                                destination: issueURL,
                                label: {
                                    Label(
                                        "Report a bug or suggest an idea",
                                        systemImage: "bubble.left.and.bubble.right"
                                    )
                                }
                            )
                        }

                        HStack {
                            Text("Copyright")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("© moses0823")
                        }
                        .font(.subheadline)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: 520)
            }
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 28)
    }
}
