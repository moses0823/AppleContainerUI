import AppKit
import Combine
import Foundation

enum AppUpdateState: Equatable {
    case idle
    case checking
    case downloading(version: String)
    case openingDiskImage(version: String)
    case upToDate(version: String)
    case noRelease
    case noDMG
    case openedDiskImage(version: String, filename: String)
    case needsMount(version: String, filename: String)
    case failed(String)

    var isWorking: Bool {
        switch self {
        case .checking, .downloading, .openingDiskImage:
            true
        default:
            false
        }
    }
}

enum ReleaseVersion {
    static func isNewer(_ candidate: String, than current: String) -> Bool? {
        guard let candidateParts = components(candidate),
              let currentParts = components(current) else {
            return nil
        }

        for index in 0..<max(candidateParts.count, currentParts.count) {
            let candidatePart = index < candidateParts.count ? candidateParts[index] : 0
            let currentPart = index < currentParts.count ? currentParts[index] : 0
            if candidatePart != currentPart {
                return candidatePart > currentPart
            }
        }
        return false
    }

    private static func components(_ version: String) -> [Int]? {
        var value = version.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.first == "v" || value.first == "V" {
            value.removeFirst()
        }
        value = value.split(whereSeparator: { $0 == "-" || $0 == "+" }).first.map(String.init) ?? value
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == parts.count, numbers.allSatisfy({ $0 >= 0 }) else {
            return nil
        }
        return numbers
    }
}

@MainActor
final class AppUpdateService: ObservableObject {
    @Published private(set) var state: AppUpdateState = .idle

    private struct Release: Decodable {
        let tagName: String
        let assets: [Asset]

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case assets
        }
    }

    private struct Asset: Decodable {
        let name: String
        let browserDownloadURL: URL
        let size: Int64

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
            case size
        }
    }

    private enum UpdateError: LocalizedError {
        case noRelease
        case invalidResponse
        case httpStatus(Int)
        case invalidDownloadURL
        case invalidAssetName
        case downloadsDirectoryUnavailable
        case assetSizeMismatch
        case invalidVersion

        var errorDescription: String? {
            switch self {
            case .noRelease:
                "No published release was found."
            case .invalidResponse:
                "GitHub returned an invalid response."
            case .httpStatus(let status):
                "GitHub returned HTTP \(status)."
            case .invalidDownloadURL:
                "The release contains an invalid download URL."
            case .invalidAssetName:
                "The release does not contain a valid DMG filename."
            case .downloadsDirectoryUnavailable:
                "The Downloads folder is unavailable."
            case .assetSizeMismatch:
                "The downloaded DMG size does not match the release asset."
            case .invalidVersion:
                "The release tag or installed app version is not a valid numeric version."
            }
        }
    }

    private struct DownloadedDiskImage {
        let version: String
        let url: URL
    }

    private let fileManager = FileManager.default
    private var downloadedDiskImage: DownloadedDiskImage?
    private let latestReleaseURL = URL(
        string: "https://api.github.com/repos/moses0823/AppleContainerUI/releases/latest"
    )!

    func checkForUpdates(currentVersion: String) async {
        guard !state.isWorking else { return }
        state = .checking

        do {
            let release = try await fetchLatestRelease()
            guard let hasUpdate = ReleaseVersion.isNewer(release.tagName, than: currentVersion) else {
                throw UpdateError.invalidVersion
            }
            guard hasUpdate else {
                state = .upToDate(version: currentVersion)
                return
            }

            guard let asset = release.assets.first(where: {
                $0.name.lowercased().hasSuffix(".dmg")
            }) else {
                state = .noDMG
                return
            }

            state = .downloading(version: release.tagName)
            let diskImageURL = try await download(asset, version: release.tagName)
            downloadedDiskImage = DownloadedDiskImage(version: release.tagName, url: diskImageURL)

            state = .openingDiskImage(version: release.tagName)
            openDownloadedDiskImage()
        } catch UpdateError.noRelease {
            state = .noRelease
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func openDownloadedDiskImage() {
        guard let downloadedDiskImage else { return }
        if NSWorkspace.shared.open(downloadedDiskImage.url) {
            state = .openedDiskImage(
                version: downloadedDiskImage.version,
                filename: downloadedDiskImage.url.lastPathComponent
            )
        } else {
            NSLog("macOS could not open downloaded disk image: %@", downloadedDiskImage.url.path)
            state = .needsMount(
                version: downloadedDiskImage.version,
                filename: downloadedDiskImage.url.lastPathComponent
            )
        }
    }

    private func fetchLatestRelease() async throws -> Release {
        var request = URLRequest(url: latestReleaseURL)
        request.setValue("AppleContainerUI", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw UpdateError.invalidResponse
        }
        if response.statusCode == 404 {
            throw UpdateError.noRelease
        }
        guard (200..<300).contains(response.statusCode) else {
            throw UpdateError.httpStatus(response.statusCode)
        }
        return try JSONDecoder().decode(Release.self, from: data)
    }

    private func download(_ asset: Asset, version: String) async throws -> URL {
        guard asset.browserDownloadURL.scheme == "https",
              asset.browserDownloadURL.host?.lowercased() == "github.com" else {
            throw UpdateError.invalidDownloadURL
        }

        var request = URLRequest(url: asset.browserDownloadURL, timeoutInterval: 600)
        request.setValue("AppleContainerUI", forHTTPHeaderField: "User-Agent")
        request.setValue("application/octet-stream", forHTTPHeaderField: "Accept")
        let (temporaryURL, response) = try await URLSession.shared.download(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw UpdateError.invalidResponse
        }
        guard (200..<300).contains(response.statusCode) else {
            throw UpdateError.httpStatus(response.statusCode)
        }

        let attributes = try fileManager.attributesOfItem(atPath: temporaryURL.path)
        let downloadedSize = (attributes[.size] as? NSNumber)?.int64Value ?? -1
        if asset.size > 0 && downloadedSize != asset.size {
            throw UpdateError.assetSizeMismatch
        }

        let filename = URL(fileURLWithPath: asset.name).lastPathComponent
        guard filename.lowercased().hasSuffix(".dmg") else {
            throw UpdateError.invalidAssetName
        }
        guard let downloadsURL = fileManager.urls(
            for: .downloadsDirectory,
            in: .userDomainMask
        ).first else {
            throw UpdateError.downloadsDirectoryUnavailable
        }
        try fileManager.createDirectory(at: downloadsURL, withIntermediateDirectories: true)

        let assetName = (filename as NSString).deletingPathExtension
        let safeVersion = String(version.map { character in
            character.isLetter || character.isNumber || ".-_".contains(character)
                ? character
                : "-"
        })
        let baseName = "\(assetName)-\(safeVersion)"
        var destinationURL = downloadsURL.appendingPathComponent("\(baseName).dmg")
        var suffix = 2
        while fileManager.fileExists(atPath: destinationURL.path) {
            destinationURL = downloadsURL.appendingPathComponent("\(baseName)-\(suffix).dmg")
            suffix += 1
        }

        try fileManager.moveItem(at: temporaryURL, to: destinationURL)
        return destinationURL
    }
}
