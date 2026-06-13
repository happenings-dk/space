import Foundation

enum DiskScannerError: Error {
    case volumeUnavailable
}

struct DiskScanner: Sendable {
    func scan() async throws -> SpaceReport {
        async let volume = volumeSnapshot()
        async let candidates = cleanupCandidates()

        return SpaceReport(
            volume: try await volume,
            candidates: try await candidates,
            scannedAt: Date()
        )
    }

    func volumeSnapshot() throws -> VolumeSnapshot {
        let homeURL = FileManager.default.homeDirectoryForCurrentUser
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]

        let values = try homeURL.resourceValues(forKeys: keys)
        guard let total = values.volumeTotalCapacity else {
            throw DiskScannerError.volumeUnavailable
        }

        let available = values.volumeAvailableCapacityForImportantUsage
            ?? Int64(values.volumeAvailableCapacity ?? 0)

        return VolumeSnapshot(
            totalBytes: Int64(total),
            availableBytes: max(0, available)
        )
    }

    func cleanupCandidates() async throws -> [CleanupCandidate] {
        try await Task.detached(priority: .utility) {
            try cleanupCandidatesSync()
        }.value
    }

    private func cleanupCandidatesSync() throws -> [CleanupCandidate] {
        let targets = defaultTargets().filter {
            FileManager.default.fileExists(atPath: $0.path.path)
        }
        let sizes = DirectorySizer.sizesOfItems(at: targets.map(\.path))

        return targets.compactMap { target in
            let size = sizes[target.path.standardizedFileURL.path] ?? 0
            guard size > 0 else { return nil }

            return CleanupCandidate(
                name: target.name,
                category: target.category,
                path: target.path,
                sizeBytes: size,
                risk: target.risk,
                recommendation: target.recommendation,
                command: target.command
            )
        }
        .sorted {
                if $0.risk.sortOrder == $1.risk.sortOrder {
                    return $0.sizeBytes > $1.sizeBytes
                }
                return $0.risk.sortOrder < $1.risk.sortOrder
        }
    }

    func defaultTargets() -> [ScanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        func homePath(_ path: String) -> URL {
            home.appendingPathComponent(path)
        }

        return [
            ScanTarget(
                name: "Trash",
                category: "Obvious cleanup",
                path: homePath(".Trash"),
                risk: .low,
                recommendation: "Review and empty items you no longer need.",
                command: nil
            ),
            ScanTarget(
                name: "Downloads",
                category: "Review",
                path: homePath("Downloads"),
                risk: .medium,
                recommendation: "Sort by size or date and remove installers, archives, and old exports.",
                command: nil
            ),
            ScanTarget(
                name: "User caches",
                category: "Caches",
                path: homePath("Library/Caches"),
                risk: .low,
                recommendation: "Usually safe to prune app caches after quitting affected apps.",
                command: nil
            ),
            ScanTarget(
                name: "Homebrew cache",
                category: "Developer",
                path: homePath("Library/Caches/Homebrew"),
                risk: .low,
                recommendation: "Remove downloaded bottles and old formula cache.",
                command: "brew cleanup --prune=all"
            ),
            ScanTarget(
                name: "Xcode DerivedData",
                category: "Developer",
                path: homePath("Library/Developer/Xcode/DerivedData"),
                risk: .low,
                recommendation: "Xcode will rebuild this. Quit Xcode before pruning.",
                command: "rm -rf ~/Library/Developer/Xcode/DerivedData/*"
            ),
            ScanTarget(
                name: "Xcode archives",
                category: "Developer",
                path: homePath("Library/Developer/Xcode/Archives"),
                risk: .medium,
                recommendation: "Keep archives you still need for symbolication or distribution.",
                command: nil
            ),
            ScanTarget(
                name: "iOS DeviceSupport",
                category: "Developer",
                path: homePath("Library/Developer/Xcode/iOS DeviceSupport"),
                risk: .low,
                recommendation: "Old device support folders are typically safe to remove.",
                command: nil
            ),
            ScanTarget(
                name: "CoreSimulator devices",
                category: "Developer",
                path: homePath("Library/Developer/CoreSimulator/Devices"),
                risk: .medium,
                recommendation: "Delete unavailable simulators from Xcode or run simctl after review.",
                command: "xcrun simctl delete unavailable"
            ),
            ScanTarget(
                name: "Docker Desktop data",
                category: "Containers and VMs",
                path: homePath("Library/Containers/com.docker.docker/Data"),
                risk: .medium,
                recommendation: "Use Docker Desktop or Docker prune commands instead of deleting this folder directly.",
                command: "docker system prune"
            ),
            ScanTarget(
                name: "Docker shared data",
                category: "Containers and VMs",
                path: homePath("Library/Group Containers/group.com.docker"),
                risk: .medium,
                recommendation: "Docker Desktop stores shared app and VM state here. Prefer Docker Desktop cleanup or prune commands.",
                command: "docker system prune --volumes"
            ),
            ScanTarget(
                name: "Docker CLI state",
                category: "Containers and VMs",
                path: homePath(".docker"),
                risk: .medium,
                recommendation: "Review contexts, buildx builders, and CLI state before removing anything.",
                command: "docker builder prune"
            ),
            ScanTarget(
                name: "Docker build cache",
                category: "Containers and VMs",
                path: homePath(".docker/buildx"),
                risk: .low,
                recommendation: "Prune stale builder cache if Docker builds are taking significant space.",
                command: "docker builder prune --all"
            ),
            ScanTarget(
                name: "Colima",
                category: "Containers and VMs",
                path: homePath(".colima"),
                risk: .medium,
                recommendation: "Colima VM disk images can be large. Stop Colima and delete unused profiles through Colima commands.",
                command: "colima prune"
            ),
            ScanTarget(
                name: "Lima",
                category: "Containers and VMs",
                path: homePath(".lima"),
                risk: .medium,
                recommendation: "Lima stores VM disks here. Delete only instances you recognize and no longer use.",
                command: "limactl prune"
            ),
            ScanTarget(
                name: "OrbStack",
                category: "Containers and VMs",
                path: homePath("Library/Group Containers/HUAQ24HBR6.dev.orbstack"),
                risk: .medium,
                recommendation: "Use OrbStack's UI or prune commands for unused images, containers, volumes, and machines.",
                command: nil
            ),
            ScanTarget(
                name: "Rancher Desktop",
                category: "Containers and VMs",
                path: homePath("Library/Application Support/rancher-desktop"),
                risk: .medium,
                recommendation: "Use Rancher Desktop cleanup/reset actions or nerdctl prune commands.",
                command: "nerdctl system prune"
            ),
            ScanTarget(
                name: "Rancher Desktop state",
                category: "Containers and VMs",
                path: homePath(".rd"),
                risk: .medium,
                recommendation: "Review Rancher Desktop runtime state before deleting profiles or VM data.",
                command: nil
            ),
            ScanTarget(
                name: "Podman containers",
                category: "Containers and VMs",
                path: homePath(".local/share/containers"),
                risk: .medium,
                recommendation: "Use Podman prune commands so images, containers, and volumes are cleaned consistently.",
                command: "podman system prune --all"
            ),
            ScanTarget(
                name: "Rootless Docker data",
                category: "Containers and VMs",
                path: homePath(".local/share/docker"),
                risk: .medium,
                recommendation: "Rootless Docker can store images, volumes, and build cache here. Use Docker prune commands first.",
                command: "docker system prune --volumes"
            ),
            ScanTarget(
                name: "containerd data",
                category: "Containers and VMs",
                path: homePath(".local/share/containerd"),
                risk: .medium,
                recommendation: "Review the runtime using this store before deleting containerd data directly.",
                command: nil
            ),
            ScanTarget(
                name: "minikube",
                category: "Containers and VMs",
                path: homePath(".minikube"),
                risk: .medium,
                recommendation: "minikube profiles, images, and VM disks live here. Delete only clusters you no longer need.",
                command: nil
            ),
            ScanTarget(
                name: "kind",
                category: "Containers and VMs",
                path: homePath(".kind"),
                risk: .medium,
                recommendation: "kind keeps cluster state here. Delete named clusters through kind after review.",
                command: nil
            ),
            ScanTarget(
                name: "Kubernetes cache",
                category: "Containers and VMs",
                path: homePath(".kube/cache"),
                risk: .low,
                recommendation: "Cached discovery data can be recreated by kubectl.",
                command: nil
            ),
            ScanTarget(
                name: "Multipass",
                category: "Containers and VMs",
                path: homePath("Library/Application Support/multipassd"),
                risk: .medium,
                recommendation: "Delete unused Multipass instances through the Multipass CLI.",
                command: nil
            ),
            ScanTarget(
                name: "Vagrant machines",
                category: "Containers and VMs",
                path: homePath(".vagrant.d"),
                risk: .medium,
                recommendation: "Remove unused boxes with Vagrant commands instead of deleting active machine state.",
                command: "vagrant box prune"
            ),
            ScanTarget(
                name: "UTM virtual machines",
                category: "Containers and VMs",
                path: homePath("Library/Containers/com.utmapp.UTM/Data/Documents"),
                risk: .high,
                recommendation: "These are virtual machine documents. Back up or export anything important before deleting.",
                command: nil
            ),
            ScanTarget(
                name: "VirtualBox VMs",
                category: "Containers and VMs",
                path: homePath("VirtualBox VMs"),
                risk: .high,
                recommendation: "These are full virtual machines. Remove only VMs you are sure you no longer need.",
                command: nil
            ),
            ScanTarget(
                name: "Parallels VMs",
                category: "Containers and VMs",
                path: homePath("Parallels"),
                risk: .high,
                recommendation: "Parallels VM bundles can be very large. Back up before removing.",
                command: nil
            ),
            ScanTarget(
                name: "npm cache",
                category: "Developer",
                path: homePath(".npm"),
                risk: .low,
                recommendation: "Clean package cache if you need quick space.",
                command: "npm cache clean --force"
            ),
            ScanTarget(
                name: "pnpm store",
                category: "Developer",
                path: homePath("Library/pnpm/store"),
                risk: .low,
                recommendation: "Prune unreferenced packages from the pnpm content-addressable store.",
                command: "pnpm store prune"
            ),
            ScanTarget(
                name: "pip cache",
                category: "Developer",
                path: homePath("Library/Caches/pip"),
                risk: .low,
                recommendation: "Remove cached Python packages.",
                command: "python3 -m pip cache purge"
            ),
            ScanTarget(
                name: "Application logs",
                category: "Logs",
                path: homePath("Library/Logs"),
                risk: .low,
                recommendation: "Old logs are usually safe to remove after closing related apps.",
                command: nil
            ),
            ScanTarget(
                name: "Screen recordings",
                category: "Media",
                path: homePath("Movies"),
                risk: .medium,
                recommendation: "Review large recordings and exports before removing anything.",
                command: nil
            ),
            ScanTarget(
                name: "Pictures",
                category: "Media",
                path: homePath("Pictures"),
                risk: .high,
                recommendation: "Large media libraries can dominate disk usage. Back up before deleting.",
                command: nil
            )
        ]
    }
}

enum DirectorySizer {
    static func sizeOfItem(at url: URL) -> Int64 {
        if let directSize = allocatedSizeOfFile(at: url) {
            return directSize
        }

        return sizeUsingDu(at: url)
    }

    static func sizesOfItems(at urls: [URL]) -> [String: Int64] {
        guard !urls.isEmpty else { return [:] }

        var sizes = sizesUsingDu(at: urls)
        for url in urls where sizes[url.standardizedFileURL.path] == nil {
            sizes[url.standardizedFileURL.path] = sizeOfItem(at: url)
        }
        return sizes
    }

    private static func allocatedSizeOfFile(at url: URL) -> Int64? {
        guard let values = try? url.resourceValues(forKeys: [
            .isRegularFileKey,
            .fileAllocatedSizeKey,
            .totalFileAllocatedSizeKey
        ]) else {
            return nil
        }

        guard values.isRegularFile == true else {
            return nil
        }

        let size = values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0
        return Int64(size)
    }

    private static func sizeUsingDu(at url: URL) -> Int64 {
        sizesUsingDu(at: [url])[url.standardizedFileURL.path] ?? 0
    }

    private static func sizesUsingDu(at urls: [URL]) -> [String: Int64] {
        guard !urls.isEmpty else { return [:] }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/du")
        process.arguments = ["-sk"] + urls.map(\.path)

        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return [:]
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        guard let raw = String(data: data, encoding: .utf8) else {
            return [:]
        }

        var result: [String: Int64] = [:]
        for line in raw.split(separator: "\n", omittingEmptySubsequences: true) {
            let parts = line.split(maxSplits: 1, whereSeparator: \.isWhitespace)
            guard
                parts.count == 2,
                let kilobytes = Int64(parts[0])
            else {
                continue
            }

            let path = String(parts[1])
            result[URL(fileURLWithPath: path).standardizedFileURL.path] = kilobytes * 1024
        }

        return result
    }
}
