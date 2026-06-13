import AppKit
import SwiftUI

struct SpacePopover: View {
    let model: SpaceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HeaderView(model: model)

            switch model.state {
            case .idle:
                EmptyStateView(refresh: model.refresh)
            case .scanning:
                ScanningView()
            case let .loaded(report):
                ReportView(
                    report: report,
                    appUpdate: model.appUpdate,
                    isInstallingUpdate: model.isInstallingUpdate,
                    reveal: model.reveal,
                    copyCommand: model.copyCommand,
                    installAppUpdate: model.installAppUpdate,
                    openAppRelease: model.openAppRelease
                )
            case let .failed(message):
                FailureView(message: message, refresh: model.refresh)
            }
        }
        .padding(22)
        .background(.regularMaterial)
        .task {
            if case .idle = model.state {
                model.refresh()
            }
            model.checkForUpdates()
        }
    }
}

struct HeaderView: View {
    let model: SpaceModel

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Space")
                    .font(.system(size: 30, weight: .bold))
                Text("Disk usage and cleanup suggestions")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            ProgressView()
                .controlSize(.small)
                .opacity(model.isRefreshing || model.isCheckingForUpdates || model.isInstallingUpdate ? 1 : 0)
                .accessibilityLabel("Working")

            Button("Refresh", systemImage: "arrow.clockwise", action: model.refresh)
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .disabled(model.isScanning)
                .help("Refresh disk usage")

            Menu {
                Button("Check for Updates", action: model.checkForUpdates)
                    .disabled(model.isCheckingForUpdates)
                if model.appUpdate.isUpdateAvailable, model.appUpdate.downloadURL != nil {
                    Button("Install App Update", action: model.installAppUpdate)
                        .disabled(model.isInstallingUpdate)
                }
                if model.appUpdate.releasePageURL != nil || model.appUpdate.downloadURL != nil {
                    Button("Open App Release", action: model.openAppRelease)
                }
                Divider()
                SettingsLink {
                    Text("Settings")
                }
                Divider()
                Button("Quit Space", action: model.quit)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.button)
            .buttonStyle(.bordered)
            .help("More")
        }
    }
}

struct EmptyStateView: View {
    let refresh: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No Scan Yet", systemImage: "internaldrive")
        } description: {
            Text("Scan your disk to see available space and cleanup candidates.")
        } actions: {
            Button("Scan", action: refresh)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ScanningView: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
            Text("Scanning common cleanup locations...")
                .font(.headline)
            Text("Large developer folders, caches, downloads, logs, and media libraries are being measured.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct FailureView: View {
    let message: String
    let refresh: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Scan Failed", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("Try Again", action: refresh)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ReportView: View {
    let report: SpaceReport
    let appUpdate: AppUpdateStatus
    let isInstallingUpdate: Bool
    let reveal: (CleanupCandidate) -> Void
    let copyCommand: (String) -> Void
    let installAppUpdate: () -> Void
    let openAppRelease: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VolumeOverview(report: report)
                AppUpdateView(
                    update: appUpdate,
                    isInstallingUpdate: isInstallingUpdate,
                    installAppUpdate: installAppUpdate,
                    openAppRelease: openAppRelease
                )
                SuggestionsSummary(report: report)
                CandidateList(
                    candidates: report.largestCandidates,
                    reveal: reveal,
                    copyCommand: copyCommand
                )
            }
            .padding(.bottom, 2)
        }
        .scrollIndicators(.hidden)
    }
}

struct VolumeOverview: View {
    let report: SpaceReport

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ByteFormatStyle.compact(report.volume.availableBytes))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                    Text("available")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Int(report.volume.usedFraction * 100))% used")
                        .font(.title3.weight(.semibold))
                    Text("\(ByteFormatStyle.compact(report.volume.usedBytes)) of \(ByteFormatStyle.compact(report.volume.totalBytes))")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            ProgressView(value: report.volume.usedFraction)
                .tint(tintColor)
                .accessibilityLabel("Disk used")
                .accessibilityValue("\(Int(report.volume.usedFraction * 100)) percent")

            Text("Updated \(report.scannedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.quaternary.opacity(0.8), in: .rect(cornerRadius: 8))
    }

    private var tintColor: Color {
        switch report.volume.availableFraction {
        case ..<0.08: .red
        case ..<0.15: .orange
        default: .green
        }
    }
}

struct AppUpdateView: View {
    let update: AppUpdateStatus
    let isInstallingUpdate: Bool
    let installAppUpdate: () -> Void
    let openAppRelease: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "app.badge")
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("Space \(update.currentVersion)")
                        .font(.headline)
                    VersionBadge(status: badgeStatus)
                }

                Text(detailText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            if update.isUpdateAvailable, update.downloadURL != nil {
                Button("Install", systemImage: "arrow.down.app", action: installAppUpdate)
                    .disabled(isInstallingUpdate)
            } else if update.releasePageURL != nil || update.downloadURL != nil {
                Button("Release", systemImage: "safari", action: openAppRelease)
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .padding(12)
        .background(.quaternary.opacity(0.8), in: .rect(cornerRadius: 8))
        .help(helpText)
    }

    private var badgeStatus: VersionBadge.Status {
        if update.isUpdateAvailable {
            return .needsUpdate
        }
        if update.latestVersion == nil {
            return .unknown
        }
        return .current
    }

    private var detailText: String {
        if let latestVersion = update.latestVersion {
            return "Latest release \(latestVersion)"
        }
        if let githubRepository = update.githubRepository {
            return "Checking \(githubRepository)"
        }
        if !update.isConfigured {
            return "No update source configured"
        }
        return update.error ?? "Update status unavailable"
    }

    private var helpText: String {
        if let downloadURL = update.downloadURL, update.isUpdateAvailable {
            return downloadURL.absoluteString
        }
        if let error = update.error {
            return error
        }
        return update.feedURL?.absoluteString ?? "~/.space/update-feed-url"
    }
}

struct VersionBadge: View {
    enum Status {
        case current
        case needsUpdate
        case unknown
    }

    let status: Status

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.14), in: .capsule)
            .foregroundStyle(color)
    }

    private var text: String {
        switch status {
        case .current:
            "Current"
        case .needsUpdate:
            "Update"
        case .unknown:
            "Check"
        }
    }

    private var color: Color {
        switch status {
        case .current:
            .green
        case .needsUpdate:
            .orange
        case .unknown:
            .secondary
        }
    }
}

struct SuggestionsSummary: View {
    let report: SpaceReport

    var body: some View {
        HStack(spacing: 12) {
            SummaryTile(
                title: "Low-risk candidates",
                value: ByteFormatStyle.compact(report.reclaimableLowRiskBytes),
                systemImage: "sparkles"
            )
            SummaryTile(
                title: "Items found",
                value: "\(report.candidates.count)",
                systemImage: "folder.badge.questionmark"
            )
            SummaryTile(
                title: "Largest item",
                value: ByteFormatStyle.compact(report.largestCandidates.first?.sizeBytes ?? 0),
                systemImage: "chart.bar.xaxis"
            )
        }
    }
}

struct SummaryTile: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.title3.weight(.bold))
                .minimumScaleFactor(0.75)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 108)
        .padding(12)
        .background(.quaternary.opacity(0.8), in: .rect(cornerRadius: 8))
    }
}

struct CandidateList: View {
    let candidates: [CleanupCandidate]
    let reveal: (CleanupCandidate) -> Void
    let copyCommand: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Cleanup Suggestions")
                .font(.headline)

            if candidates.isEmpty {
                Text("No obvious cleanup candidates were found.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(.quaternary.opacity(0.8), in: .rect(cornerRadius: 8))
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(candidates) { candidate in
                        CandidateRow(
                            candidate: candidate,
                            reveal: reveal,
                            copyCommand: copyCommand
                        )
                    }
                }
            }
        }
    }
}

struct CandidateRow: View {
    let candidate: CleanupCandidate
    let reveal: (CleanupCandidate) -> Void
    let copyCommand: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: iconName)
                            .foregroundStyle(riskColor)
                        Text(candidate.name)
                            .font(.headline)
                    }

                    Text(candidate.category)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text(ByteFormatStyle.compact(candidate.sizeBytes))
                        .font(.title3.weight(.bold))
                    Text("\(candidate.risk.rawValue) risk")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(riskColor)
                }
            }

            Text(candidate.recommendation)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(candidate.path.path)
                .font(.caption.monospaced())
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack {
                Button("Reveal", systemImage: "folder", action: { reveal(candidate) })
                    .disabled(!candidate.canReveal)

                if let command = candidate.command {
                    Button("Copy Command", systemImage: "terminal", action: { copyCommand(command) })
                        .help(command)
                }

                Spacer()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(14)
        .background(.quaternary.opacity(0.8), in: .rect(cornerRadius: 8))
    }

    private var iconName: String {
        switch candidate.risk {
        case .low: "checkmark.seal"
        case .medium: "exclamationmark.circle"
        case .high: "lock.shield"
        }
    }

    private var riskColor: Color {
        switch candidate.risk {
        case .low: .green
        case .medium: .orange
        case .high: .red
        }
    }
}

struct SettingsView: View {
    var body: some View {
        Form {
            LabeledContent("Cleanup behavior") {
                Text("Space only reports and reveals files. It never deletes anything.")
                    .foregroundStyle(.secondary)
            }
            LabeledContent("Scanned locations") {
                Text("Caches, Downloads, developer folders, logs, media folders, and Trash.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(width: 460)
    }
}

#Preview {
    SpacePopover(model: SpaceModel())
}
