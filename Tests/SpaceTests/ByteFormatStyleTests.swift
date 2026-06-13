import Foundation
import Testing
@testable import Space

struct ByteFormatStyleTests {
    @Test
    func byteFormattingProducesReadableUnits() {
        let formatted = ByteFormatStyle.compact(1_500_000_000)
        #expect(formatted.contains("GB") || formatted.contains("MB"))
    }

    @Test
    func volumeFractionsHandleEmptyTotals() {
        let snapshot = VolumeSnapshot(totalBytes: 0, availableBytes: 0)
        #expect(snapshot.usedFraction == 0)
        #expect(snapshot.availableFraction == 0)
    }

    @Test
    func lowRiskBytesOnlyIncludeLowRiskCandidates() {
        let report = SpaceReport(
            volume: VolumeSnapshot(totalBytes: 100, availableBytes: 50),
            candidates: [
                CleanupCandidate(
                    name: "Cache",
                    category: "Caches",
                    path: URL(fileURLWithPath: "/tmp/cache"),
                    sizeBytes: 10,
                    risk: .low,
                    recommendation: "Remove cache.",
                    command: nil
                ),
                CleanupCandidate(
                    name: "Photos",
                    category: "Media",
                    path: URL(fileURLWithPath: "/tmp/photos"),
                    sizeBytes: 90,
                    risk: .high,
                    recommendation: "Back up first.",
                    command: nil
                )
            ],
            scannedAt: Date()
        )

        #expect(report.reclaimableLowRiskBytes == 10)
    }

    @Test
    func defaultTargetsIncludeCommonContainerAndVMStores() {
        let names = Set(DiskScanner().defaultTargets().map(\.name))

        #expect(names.contains("Docker Desktop data"))
        #expect(names.contains("Docker shared data"))
        #expect(names.contains("Colima"))
        #expect(names.contains("Lima"))
        #expect(names.contains("OrbStack"))
        #expect(names.contains("Rancher Desktop"))
        #expect(names.contains("Podman containers"))
        #expect(names.contains("minikube"))
        #expect(names.contains("kind"))
        #expect(names.contains("UTM virtual machines"))
        #expect(names.contains("VirtualBox VMs"))
        #expect(names.contains("Parallels VMs"))
    }

    @Test
    func batchedDirectorySizingReturnsEntriesForMultiplePaths() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let first = root.appendingPathComponent("first", isDirectory: true)
        let second = root.appendingPathComponent("second", isDirectory: true)

        try FileManager.default.createDirectory(at: first, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: second, withIntermediateDirectories: true)
        try Data(repeating: 1, count: 1024).write(to: first.appendingPathComponent("a.bin"))
        try Data(repeating: 2, count: 2048).write(to: second.appendingPathComponent("b.bin"))
        defer {
            try? FileManager.default.removeItem(at: root)
        }

        let sizes = DirectorySizer.sizesOfItems(at: [first, second])

        #expect((sizes[first.standardizedFileURL.path] ?? 0) > 0)
        #expect((sizes[second.standardizedFileURL.path] ?? 0) > 0)
    }

    @Test
    func versionComparisonHandlesPrefixedTags() {
        #expect(VersionComparison.isVersion("0.1.0", olderThan: "v0.2.0"))
        #expect(!VersionComparison.isVersion("0.2.0", olderThan: "v0.2.0"))
        #expect(!VersionComparison.isVersion("1.0.0", olderThan: "0.9.9"))
    }

    @Test
    func githubReleaseParserSelectsSpaceZipAsset() throws {
        let json = """
        {
          "tag_name": "v0.2.0",
          "html_url": "https://github.com/happenings-dk/space/releases/tag/v0.2.0",
          "assets": [
            {
              "name": "notes.txt",
              "browser_download_url": "https://example.com/notes.txt"
            },
            {
              "name": "Space-0.2.0.zip",
              "browser_download_url": "https://example.com/Space-0.2.0.zip"
            }
          ]
        }
        """.data(using: .utf8)!

        let status = try AppUpdateStore.parseGitHubRelease(
            data: json,
            currentVersion: "0.1.0",
            repository: "happenings-dk/space",
            checkedAt: Date()
        )

        #expect(status.latestVersion == "0.2.0")
        #expect(status.assetName == "Space-0.2.0.zip")
        #expect(status.isUpdateAvailable)
        #expect(status.downloadURL?.absoluteString == "https://example.com/Space-0.2.0.zip")
    }
}
