# Space

Space is a small macOS menu-bar utility that shows disk capacity and suggests places to review for cleanup. It is intentionally read-only: it reveals folders in Finder and can copy recommended cleanup commands, but it never deletes files.

Space caches the last report locally, so the popover can show useful numbers immediately on startup while a fresh scan runs in the background.

## How It Works

```mermaid
flowchart TD
    A[Space menu bar app] --> B[Load cached report]
    A --> C[Scan local disk metadata]
    C --> D[Volume free/used space]
    C --> E[Cleanup candidates]
    E --> F[Reveal in Finder]
    E --> G[Copy prune command]
    A --> H[Check app updates]
    H --> I[GitHub releases/latest]
    H --> J[Optional JSON feed]
    I --> K{Newer version?}
    J --> K
    K -- yes --> L[Download release zip]
    L --> M[Replace Space.app]
    K -- no --> N[Show current]
```

## Privacy

Space does not collect secrets. It reads local filesystem metadata to estimate disk usage, caches the last report in the user's cache directory, and only opens Finder, copies cleanup commands, or installs app updates when requested. For updates, Space checks the configured GitHub release endpoint or optional JSON feed.

## Install On macOS

Install the latest GitHub release into `~/Applications` and launch it:

```bash
curl -fsSL https://raw.githubusercontent.com/happenings-dk/space/main/scripts/install.sh | bash
```

Override the repository or install location:

```bash
SPACE_REPO=happenings-dk/space SPACE_INSTALL_DIR="$HOME/Applications" scripts/install.sh
```

## Run

```bash
swift run Space
```

## Build a menu-bar app bundle

```bash
scripts/package-app.sh
open .build/release/Space.app
```

The packaged app uses `LSUIElement`, so it appears in the menu bar without a Dock icon.

Set bundle metadata during packaging:

```bash
SPACE_VERSION=0.2.0 SPACE_BUILD=2 SPACE_GITHUB_REPO=happenings-dk/space scripts/package-app.sh
```

## Release On GitHub

Create a release zip and update metadata:

```bash
SPACE_VERSION=0.2.0 scripts/package-release.sh
```

Upload the generated zip to a GitHub release:

```bash
gh release create v0.2.0 \
  .build/dist/Space-0.2.0.zip \
  .build/dist/update.json \
  --title v0.2.0 \
  --notes "Space 0.2.0"
```

The app checks:

```text
https://api.github.com/repos/happenings-dk/space/releases/latest
```

It looks for a `.zip` asset containing `Space.app`, compares the release tag to the app bundle version, and offers `Install App Update` when a newer release is available.

To point a local build at another repository:

```bash
mkdir -p ~/.space
echo "happenings-dk/space" > ~/.space/github-repo
```

## Optional JSON Update Feed

GitHub Releases are the default. A plain JSON feed is also supported via:

```bash
mkdir -p ~/.space
echo "https://github.com/happenings-dk/space/releases/latest/download/update.json" > ~/.space/update-feed-url
```

Feed format:

```json
{
  "version": "0.2.0",
  "download_url": "https://github.com/happenings-dk/space/releases/download/v0.2.0/Space-0.2.0.zip"
}
```

## Development

Run tests:

```bash
swift test
```

Package and relaunch during local development:

```bash
scripts/package-app.sh
open .build/release/Space.app
```

## What it scans

- Free, used, and total space on the current user volume
- Trash, Downloads, user caches, logs, and common media folders
- Developer-heavy locations such as Xcode DerivedData, simulators, Homebrew cache, npm, pnpm, and pip caches
- Container and VM storage for Docker Desktop, Docker CLI/buildx, Colima, Lima, OrbStack, Rancher Desktop, Podman, rootless Docker, containerd, minikube, kind, Multipass, Vagrant, UTM, VirtualBox, and Parallels

Suggestions are risk-labeled. Low-risk entries are usually cache-like data; medium and high-risk entries should be reviewed or backed up before deleting.
