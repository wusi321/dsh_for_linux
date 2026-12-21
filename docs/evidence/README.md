# 验证证据

本目录保留 2026-12-21 在 WSL2 Ubuntu 24.04.2 LTS x86_64 上做构建与验证时的原始输出。日志中的临时 Host token 已替换为 `<redacted>`；绝对路径保留了当时的构建位置，方便对照。

| 路径 | 内容 |
| --- | --- |
| [appimage/build-log-summary.txt](appimage/build-log-summary.txt) | AppImage 成功构建的关键日志（构建门禁、运行时冒烟、electron-builder） |
| [appimage/verify-output.txt](appimage/verify-output.txt) | `tools/verify-appimage.sh` 的结构检查输出（全部通过） |
| [appimage/smoke-output.txt](appimage/smoke-output.txt) | `tools/smoke-appimage.sh`：解包 CLI 与 Xvfb GUI 冒烟 |
| [appimage/gui-cdp.txt](appimage/gui-cdp.txt) | AppImage GUI 页面的 CDP 标题/文本记录 |
| [appimage/direct-launch.log](appimage/direct-launch.log) | 在 WSL 中直接以 FUSE 运行 AppImage 的启动日志（30 秒后 timeout 结束） |
| [deb/build-log-summary.txt](deb/build-log-summary.txt) | `.deb` 成功构建的关键日志 |
| [deb/verify-output.txt](deb/verify-output.txt) | `tools/verify-deb.sh` 的结构检查输出（全部通过） |
| [deb/install-output.txt](deb/install-output.txt) | WSL 中 `dpkg -i` 安装输出 |
| [deb/uninstall-output.txt](deb/uninstall-output.txt) | WSL 中 `dpkg -r` / `dpkg --purge` 与清理检查输出 |
| [deb/smoke-installed-output.txt](deb/smoke-installed-output.txt) | 安装后的 CLI、`.desktop`、GUI 冒烟输出 |
| [deb/gui-cdp.txt](deb/gui-cdp.txt) | `.deb` GUI 页面的 CDP 标题/文本记录 |
| [source/final-checks.log](source/final-checks.log) | 聚焦 vitest 测试与中英文 README 配对检查 |
| [source/dependency-matrix.txt](source/dependency-matrix.txt) | Debian 12/13、Ubuntu 22.04/24.04 的依赖包名可用性矩阵 |

摘要、结论、限制与环境问题处理见 [../verification.md](../verification.md)；截图在 [../assets/](../assets/)。
