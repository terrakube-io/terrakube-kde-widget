# Terrakube Watch for KDE Plasma

A native Plasma 6 widget for monitoring Terrakube from a panel or desktop. The wide layout shows project health and recent runs side by side. Select a project to inspect workspaces or choose **Attention** to see failed jobs, policy issues, approvals and drift.

![Desktop dashboard](docs/desktop.png)

| Compact view | Drift alerts | Run details |
| --- | --- | --- |
| ![Compact view](docs/popup.png) | ![Paused and drifted workspaces](docs/drift.png) | ![Completed run with drift](docs/detail.png) |

These screenshots use the built-in offline demo in Plasma's native widget viewer. Demo costs and governance results are illustrative.

<details>
<summary>See an Infracost estimate and policy evaluation</summary>

![Monthly cost estimate for a completed run](docs/cost.png)

</details>

## Install on Fedora 45 KDE (x86_64)

Download `terrakube-watch-0.1.0-fedora45-x86_64.tar.gz` and `SHA256SUMS` from [v0.1.0](https://github.com/terrakube-io/terrakube-kde-widget/releases/tag/v0.1.0). In the download directory, verify the archive and install it for your user.

```bash
sha256sum -c SHA256SUMS &&
mkdir -p "$HOME/.local/share/plasma/plasmoids" &&
tar -xzf terrakube-watch-0.1.0-fedora45-x86_64.tar.gz -C "$HOME/.local/share/plasma/plasmoids"
plasmawindowed io.terrakube.watch
```

This build uses Plasma 6.8.4 and Qt 6.12.1. If the helper cannot start, check that `qt6-qtnetworkauth` and `kf6-kwallet` are installed. For other systems, build against your local Qt and KDE libraries.

## Build from source

Use a KDE Plasma 6 desktop with Qt 6.8 or newer and KDE Frameworks 6. On Fedora KDE, install the development tools and build as your desktop user.

```bash
sudo dnf install git gcc-c++ cmake ninja-build qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtnetworkauth-devel kf6-kwallet-devel extra-cmake-modules
git clone --branch v0.1.0 https://github.com/terrakube-io/terrakube-kde-widget.git
cd terrakube-kde-widget
bash scripts/install.sh
plasmawindowed io.terrakube.watch
```

The script compiles a native QML bridge and a helper, runs CTest, and installs under `~/.local/share/plasma/plasmoids/io.terrakube.watch`. Copying the QML directory alone will omit both binaries. Never run the install script as root.

## Try the widget

1. Click **Try offline demo**. Select **Drift**, then **12-drift-manual-remediate**. The job completed but the workspace still has drift.
2. Resize the window to see the wider layout. Select the settings icon and **Leave demo** to connect.
3. On your desktop or panel, open **Add Widgets** and search for **Terrakube Watch**. Each instance has separate settings. If it does not appear after installation, start a new Plasma session when convenient.

## Connect to Terrakube

Use a trusted HTTPS deployment with Terrakube's Terraform CLI browser login broker enabled. For separate hosts, enter the API base (e.g. `https://api.example.com`) and web UI base (e.g. `https://tk.example.com`). For a shared host, use `https://tk.example.com/api` and leave the second field blank.

A VM must be able to resolve and reach the server and trust its certificate. A host's `*.localhost` addresses generally point back to the guest when used inside the VM. Use a reachable deployment hostname matching its certificate and broker settings.

By default the helper keeps the token in memory until sign-out, expiry or widget unload. Closing the panel popup keeps the widget loaded. To persist across sessions, select **Remember sign-in in KWallet** before signing in. Choose **Sign in**, unlock KWallet if requested and approve a short lifetime in the browser on the same desktop. If KWallet stalls, choose **Cancel**, clear the checkbox and try again.

### Manage projects

After sign-in, expand an organization in **Watchlist** or use **Select all**. Search narrows bulk changes to matching projects. Changes are saved immediately. Choose **View dashboard** to load runs. The project list prioritizes failures and approvals. Use the page arrows to browse projects or select a status count to filter runs across all pages.

Open **Settings → Preferences** for polling, notifications and sign-out. Select **Manual only** to stop polling, or set an interval. Optional faster polling switches to 15 seconds during active jobs. Refreshes fetch the latest job per workspace within a 90-day window. Opening a run fetches optional context data for policy and Infracost.

### Account access

The widget performs monitoring reads. The CLI token can have broader account permissions. Use a least-privileged test account. Only remembered sessions store the token in KWallet. Non-secret settings, project names, IDs and expiry are stored in Plasma configuration. Sign out before removing a widget and revoke the token on the server if necessary. Removing the files alone does not clear wallet entries.

## Troubleshooting

- **Waiting for KWallet** — Check for an unlock dialog. If the wallet service is unavailable, cancel and sign in with the checkbox cleared. Temporary sign-in was tested on Fedora KDE. Persistent sign-in still needs verification.
- **A completed job shows drift** — The job status describes execution. The drift indicator describes the workspace. A successful drift check can find changes.
- **Missing cost or policy** — These depend on optional job context. A plan can still load while context is pending. Refresh to retry.

## Development

- `package/contents/ui` contains the QML views, configuration controls and offline fixtures.
- `src/bridge.cpp` launches an isolated worker and handles desktop notifications.
- `src/worker.cpp` uses Qt Network Authorization with PKCE, a loopback callback and KWallet.
- `src/api.js` adapts the queries from [Terrakube Watch for GNOME](https://github.com/terrakube-io/terrakube-gnome-extension) for Qt's JavaScript engine.

Rebuild with `bash scripts/install.sh` and reopen the standalone viewer after changes. To uninstall, sign out, remove the widget from the desktop or panel and run `kpackagetool6 --type Plasma/Applet --remove io.terrakube.watch`.

## License

[Apache License 2.0](LICENSE)
