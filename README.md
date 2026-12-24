# Terrakube Watch for KDE Plasma

A native Plasma 6 widget for monitoring Terrakube from a panel or desktop. The wide layout shows project health and recent runs side by side. Select a project to inspect workspaces or choose **Attention** to see failed jobs, policy issues, approvals and drift.

![Desktop dashboard](docs/desktop.png)

| Compact view | Drift alerts | Run details |
| --- | --- | --- |
| ![Compact view](docs/popup.png) | ![Paused and drifted workspaces](docs/drift.png) | ![Completed run with drift](docs/detail.png) |

These screenshots use the built-in offline demo in Plasma's native widget viewer. Demo costs and governance results are illustrative.

## Status

Development preview. Built on Fedora 44 with Qt 6.11 and Plasma 6.8. The API transformation tests and offline navigation have been exercised in a headless Fedora container. Live browser login, KWallet, notifications and panel integration still need desktop testing.

## Build and install

Use a KDE Plasma 6 desktop with Qt 6.8 or newer and KDE Frameworks 6. On Fedora KDE, install the development tools and build as your desktop user.

```bash
sudo dnf install git gcc-c++ cmake ninja-build qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtnetworkauth-devel kf6-kwallet-devel extra-cmake-modules
git clone https://github.com/terrakube-io/terrakube-kde-widget.git
cd terrakube-kde-widget
bash scripts/install.sh
plasmawindowed io.terrakube.watch
```

The script compiles a native QML bridge and a helper, runs CTest, and installs under `~/.local/share/plasma/plasmoids/io.terrakube.watch`. Copying the QML directory alone will omit both binaries. Never run the install script as root.

1. Click **Try offline demo**. Select **Drift**, then **12-drift-manual-remediate**. The job completed but the workspace still has drift.
2. Resize the window to see the wider layout. Select the settings icon and **Leave demo** to connect.
3. On your desktop or panel, open **Add Widgets** and search for **Terrakube Watch**. Each instance has separate settings. If it does not appear after installation, start a new Plasma session when convenient.

## Connect to Terrakube

Use a trusted HTTPS deployment with Terrakube's Terraform CLI browser login broker enabled. For separate hosts, enter the API base (e.g. `https://api.example.com`) and web UI base (e.g. `https://tk.example.com`). For a shared host, use `https://tk.example.com/api` and leave the second field blank.

A VM must be able to resolve and reach the server and trust its certificate. A host's *.localhost addresses generally point back to the guest when used inside the VM. Use a reachable deployment hostname matching its certificate and broker settings.

Choose **Sign in**, approve a short lifetime in the browser, and unlock KWallet if prompted. Choose projects in the watchlist, then go back to the dashboard. Select **Manual only** to stop polling, or set an interval. Optional faster polling switches to 15 seconds during active jobs. Refreshes fetch the latest job per workspace within a 90-day window. Opening a run fetches optional context data for policy and Infracost.

The widget performs monitoring reads. The CLI token can have broader account permissions. Use a least-privileged test account. The Qt helper stores the token and expiry in KWallet, which can persist across desktop sessions. Non-secret settings, project names, IDs and expiry are stored in Plasma configuration. Sign out before removing a widget and revoke the token on the server if necessary. Removing the files alone does not clear wallet entries.

## Development

- `package/contents/ui` contains the QML views, configuration controls and offline fixtures.
- `src/bridge.cpp` launches an isolated worker and handles desktop notifications.
- `src/worker.cpp` uses Qt Network Authorization with PKCE, a loopback callback and KWallet.
- `src/api.js` adapts the queries from [Terrakube Watch for GNOME](https://github.com/terrakube-io/terrakube-gnome-extension) for Qt's JavaScript engine.

Rebuild with `bash scripts/install.sh` and reopen the standalone viewer after changes. To uninstall, sign out, remove the widget from the desktop or panel and run `kpackagetool6 --type Plasma/Applet --remove io.terrakube.watch`.
