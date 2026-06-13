import AppKit
import Foundation
import Observation

@Observable
@MainActor
final class SpaceModel {
    enum ScanState: Equatable {
        case idle
        case scanning
        case loaded(SpaceReport)
        case failed(String)
    }

    private let scanner: DiskScanner
    private let cache: SpaceReportCache
    var state: ScanState = .idle
    var isRefreshing = false
    var isCheckingForUpdates = false
    var isInstallingUpdate = false
    var appUpdate: AppUpdateStatus = .empty
    var lastError: String?

    init(scanner: DiskScanner = DiskScanner(), cache: SpaceReportCache = SpaceReportCache()) {
        self.scanner = scanner
        self.cache = cache

        if let cachedReport = cache.load() {
            state = .loaded(cachedReport)
        }
    }

    var report: SpaceReport? {
        if case let .loaded(report) = state {
            return report
        }
        return nil
    }

    var isScanning: Bool {
        state == .scanning || isRefreshing
    }

    func refresh() {
        guard !isRefreshing else { return }

        isRefreshing = true
        lastError = nil
        if case .loaded = state {
            // Keep the current report visible while refreshing.
        } else {
            state = .scanning
        }

        Task {
            do {
                let volume = try scanner.volumeSnapshot()
                let provisionalReport = SpaceReport(
                    volume: volume,
                    candidates: report?.candidates ?? [],
                    scannedAt: Date()
                )
                state = .loaded(provisionalReport)

                let candidates = try await scanner.cleanupCandidates()
                let report = SpaceReport(
                    volume: volume,
                    candidates: candidates,
                    scannedAt: Date()
                )
                cache.save(report)
                state = .loaded(report)
            } catch {
                state = .failed(error.localizedDescription)
                lastError = error.localizedDescription
            }
            isRefreshing = false
        }
    }

    func checkForUpdates() {
        guard !isCheckingForUpdates else { return }

        isCheckingForUpdates = true
        Task {
            appUpdate = await AppUpdateStore().load()
            if let error = appUpdate.error {
                lastError = error
            }
            isCheckingForUpdates = false
        }
    }

    func openAppRelease() {
        guard let url = appUpdate.releasePageURL ?? appUpdate.downloadURL else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func installAppUpdate() {
        let update = appUpdate
        guard update.isUpdateAvailable, update.downloadURL != nil else {
            return
        }

        isInstallingUpdate = true
        lastError = nil
        Task.detached(priority: .userInitiated) {
            do {
                try AppUpdater.install(update: update)
            } catch {
                await MainActor.run {
                    self.lastError = error.localizedDescription
                    self.isInstallingUpdate = false
                }
            }
        }
    }

    func reveal(_ candidate: CleanupCandidate) {
        NSWorkspace.shared.activateFileViewerSelecting([candidate.path])
    }

    func copyCommand(_ command: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }
}

struct SpaceReportCache {
    private let fileURL: URL

    init(fileManager: FileManager = .default) {
        let baseURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        fileURL = baseURL
            .appendingPathComponent("Space", isDirectory: true)
            .appendingPathComponent("last-report.json")
    }

    func load() -> SpaceReport? {
        guard let data = try? Data(contentsOf: fileURL) else {
            return nil
        }
        return try? JSONDecoder().decode(SpaceReport.self, from: data)
    }

    func save(_ report: SpaceReport) {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(report)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Cache writes should never make the scan fail.
        }
    }
}
