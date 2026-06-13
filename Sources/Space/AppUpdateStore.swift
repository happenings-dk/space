import Foundation

struct AppUpdateStore: Sendable {
    func load(now: Date = Date()) async -> AppUpdateStatus {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        if let githubRepository = configuredGitHubRepository() {
            return await loadGitHubUpdate(repository: githubRepository, currentVersion: currentVersion, now: now)
        }

        guard let feedURL = configuredFeedURL() else {
            return AppUpdateStatus(
                currentVersion: currentVersion,
                latestVersion: nil,
                downloadURL: nil,
                releasePageURL: nil,
                feedURL: nil,
                githubRepository: nil,
                assetName: nil,
                checkedAt: now,
                error: "No GitHub repo or feed configured"
            )
        }

        do {
            let data = try await fetch(url: feedURL, timeout: 4)
            guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw AppUpdateStoreError.invalidFeed
            }

            let latestVersion = object["version"] as? String
            let downloadURLString = object["download_url"] as? String ?? object["downloadURL"] as? String
            let downloadURL = downloadURLString.flatMap(URL.init(string:))

            return AppUpdateStatus(
                currentVersion: currentVersion,
                latestVersion: latestVersion,
                downloadURL: downloadURL,
                releasePageURL: downloadURL,
                feedURL: feedURL,
                githubRepository: nil,
                assetName: downloadURL?.lastPathComponent,
                checkedAt: now,
                error: latestVersion == nil ? "Feed missing version" : nil
            )
        } catch {
            return AppUpdateStatus(
                currentVersion: currentVersion,
                latestVersion: nil,
                downloadURL: nil,
                releasePageURL: nil,
                feedURL: feedURL,
                githubRepository: nil,
                assetName: nil,
                checkedAt: now,
                error: error.localizedDescription
            )
        }
    }

    private func loadGitHubUpdate(repository: String, currentVersion: String, now: Date) async -> AppUpdateStatus {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            return AppUpdateStatus(
                currentVersion: currentVersion,
                latestVersion: nil,
                downloadURL: nil,
                releasePageURL: nil,
                feedURL: nil,
                githubRepository: repository,
                assetName: nil,
                checkedAt: now,
                error: "Invalid GitHub repository"
            )
        }

        do {
            let data = try await fetch(url: url, timeout: 4)
            return try Self.parseGitHubRelease(
                data: data,
                currentVersion: currentVersion,
                repository: repository,
                checkedAt: now
            )
        } catch {
            return AppUpdateStatus(
                currentVersion: currentVersion,
                latestVersion: nil,
                downloadURL: nil,
                releasePageURL: URL(string: "https://github.com/\(repository)/releases"),
                feedURL: nil,
                githubRepository: repository,
                assetName: nil,
                checkedAt: now,
                error: error.localizedDescription
            )
        }
    }

    private func configuredGitHubRepository() -> String? {
        let path = NSString(string: "~/.space/github-repo").expandingTildeInPath
        if let contents = try? String(contentsOfFile: path, encoding: .utf8) {
            let trimmed = contents.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }

        if let bundled = Bundle.main.infoDictionary?["SpaceGitHubRepository"] as? String,
           !bundled.isEmpty {
            return bundled
        }

        return "happenings-dk/space"
    }

    private func configuredFeedURL() -> URL? {
        let path = NSString(string: "~/.space/update-feed-url").expandingTildeInPath
        guard let contents = try? String(contentsOfFile: path, encoding: .utf8) else {
            return nil
        }

        let trimmed = contents.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        return URL(string: trimmed)
    }

    private func fetch(url: URL, timeout: TimeInterval) async throws -> Data {
        if url.isFileURL {
            return try Data(contentsOf: url)
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        let (data, _) = try await URLSession.shared.data(for: request)
        return data
    }

    static func parseGitHubRelease(
        data: Data,
        currentVersion: String,
        repository: String,
        checkedAt: Date
    ) throws -> AppUpdateStatus {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AppUpdateStoreError.invalidFeed
        }

        let tagName = object["tag_name"] as? String
        let latestVersion = tagName?.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        let releasePageURL = (object["html_url"] as? String).flatMap(URL.init(string:))
        let assets = object["assets"] as? [[String: Any]] ?? []
        let appAsset = assets.first { asset in
            guard let name = asset["name"] as? String else {
                return false
            }
            let lowercased = name.lowercased()
            return lowercased.hasSuffix(".zip") && lowercased.contains("space")
        } ?? assets.first { asset in
            guard let name = asset["name"] as? String else {
                return false
            }
            return name.lowercased().hasSuffix(".zip")
        }

        let downloadURL = (appAsset?["browser_download_url"] as? String).flatMap(URL.init(string:))
        let assetName = appAsset?["name"] as? String

        return AppUpdateStatus(
            currentVersion: currentVersion,
            latestVersion: latestVersion,
            downloadURL: downloadURL,
            releasePageURL: releasePageURL,
            feedURL: nil,
            githubRepository: repository,
            assetName: assetName,
            checkedAt: checkedAt,
            error: latestVersion == nil ? "Release missing tag" : nil
        )
    }
}

enum AppUpdateStoreError: LocalizedError {
    case invalidFeed

    var errorDescription: String? {
        switch self {
        case .invalidFeed:
            "Invalid update feed"
        }
    }
}
