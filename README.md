# Space

Space is a small macOS menu-bar utility that shows disk capacity and suggests places to review for cleanup. It is intentionally read-only: it reveals folders in Finder and can copy recommended cleanup commands, but it never deletes files.

Space caches the last report locally, so the popover can show useful numbers immediately on startup while a fresh scan runs in the background.

## Privacy

Space does not use network APIs and does not collect secrets. It reads local filesystem metadata to estimate disk usage, caches the last report in the user's cache directory, and only opens Finder or copies cleanup commands when requested.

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

## What it scans

- Free, used, and total space on the current user volume
- Trash, Downloads, user caches, logs, and common media folders
- Developer-heavy locations such as Xcode DerivedData, simulators, Homebrew cache, npm, pnpm, and pip caches
- Container and VM storage for Docker Desktop, Docker CLI/buildx, Colima, Lima, OrbStack, Rancher Desktop, Podman, rootless Docker, containerd, minikube, kind, Multipass, Vagrant, UTM, VirtualBox, and Parallels

Suggestions are risk-labeled. Low-risk entries are usually cache-like data; medium and high-risk entries should be reviewed or backed up before deleting.
