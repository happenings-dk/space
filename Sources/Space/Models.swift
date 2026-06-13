import Foundation

enum CleanupRisk: String, CaseIterable, Codable, Sendable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"

    var sortOrder: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }
}

struct VolumeSnapshot: Codable, Equatable, Sendable {
    var totalBytes: Int64
    var availableBytes: Int64

    var usedBytes: Int64 {
        max(0, totalBytes - availableBytes)
    }

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }

    var availableFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(availableBytes) / Double(totalBytes)
    }
}

struct CleanupCandidate: Codable, Identifiable, Equatable, Sendable {
    var id: String { path.path }
    var name: String
    var category: String
    var path: URL
    var sizeBytes: Int64
    var risk: CleanupRisk
    var recommendation: String
    var command: String?

    var canReveal: Bool {
        FileManager.default.fileExists(atPath: path.path)
    }
}

struct SpaceReport: Codable, Equatable, Sendable {
    var volume: VolumeSnapshot
    var candidates: [CleanupCandidate]
    var scannedAt: Date

    var reclaimableLowRiskBytes: Int64 {
        candidates
            .filter { $0.risk == .low }
            .reduce(Int64(0)) { $0 + $1.sizeBytes }
    }

    var largestCandidates: [CleanupCandidate] {
        candidates.sorted {
            if $0.sizeBytes == $1.sizeBytes {
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            return $0.sizeBytes > $1.sizeBytes
        }
    }
}

struct AppUpdateStatus: Equatable, Sendable {
    let currentVersion: String
    let latestVersion: String?
    let downloadURL: URL?
    let releasePageURL: URL?
    let feedURL: URL?
    let githubRepository: String?
    let assetName: String?
    let checkedAt: Date?
    let error: String?

    var isConfigured: Bool {
        feedURL != nil || githubRepository != nil
    }

    var isUpdateAvailable: Bool {
        guard let latestVersion else {
            return false
        }
        return VersionComparison.isVersion(currentVersion, olderThan: latestVersion)
    }

    static let empty = AppUpdateStatus(
        currentVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0",
        latestVersion: nil,
        downloadURL: nil,
        releasePageURL: nil,
        feedURL: nil,
        githubRepository: nil,
        assetName: nil,
        checkedAt: nil,
        error: nil
    )
}

struct ScanTarget: Sendable {
    var name: String
    var category: String
    var path: URL
    var risk: CleanupRisk
    var recommendation: String
    var command: String?
}

enum ByteFormatStyle {
    static func string(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: bytes)
    }

    static func compact(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        formatter.includesActualByteCount = false
        return formatter.string(fromByteCount: bytes)
    }
}

enum VersionComparison {
    static func isVersion(_ lhs: String, olderThan rhs: String) -> Bool {
        compare(lhs, rhs) == .orderedAscending
    }

    private static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let lhsParts = numericParts(lhs)
        let rhsParts = numericParts(rhs)
        let count = max(lhsParts.count, rhsParts.count)

        for index in 0..<count {
            let left = index < lhsParts.count ? lhsParts[index] : 0
            let right = index < rhsParts.count ? rhsParts[index] : 0
            if left < right { return .orderedAscending }
            if left > right { return .orderedDescending }
        }

        return .orderedSame
    }

    private static func numericParts(_ version: String) -> [Int] {
        version
            .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            .split { !$0.isNumber }
            .compactMap { Int($0) }
    }
}
