# 构建与验证助手

这些脚本用于获取官方源码、交叉构建和验证 Linux 安装包，不是 DSH 产品的一部分，也不会安装进 `.deb` 或 AppImage。DSH 的产品改动全部包含在 [dist/dsh-linux-packages.patch](../dist/dsh-linux-packages.patch) 中。

## 1. 准备源码

```sh
bash tools/bootstrap-source.sh
```

脚本会克隆官方 `deepseek-harness` 的 `dsh-v0.3.0-rc.4` 标签到 `upstream/deepseek-harness`（该目录被 `.gitignore` 排除），切换到 `feat/linux-packages` 并应用 `dist/dsh-linux-packages.patch`。已有 checkout 时会直接复用。

## 2. 在 WSL 中构建（本次使用的路径）

在 WSL Ubuntu x64 里进入本工作区（Windows 路径通常可从 `/mnt/d/桌面/dsh_for_linux` 访问）：

```sh
bash tools/setup-build-env.sh                         # 一次性：用户级 Node 24.24.0 + pnpm 11.28.5
bash tools/sync-to-wsl.sh                             # 同步源码到 ~/dsh-for-linux-build/src（ext4）
bash tools/wsl-pnpm-install.sh                        # pnpm install --frozen-lockfile
bash tools/build-linux-in-wsl.sh appimage             # 构建 AppImage，日志 appimage-build.log
bash tools/build-linux-in-wsl.sh deb                  # 构建 .deb，日志 deb-build.log
```

产物都在 `~/dsh-for-linux-build/src/apps/desktop/.desktop-build/targets/linux-x64/unsigned-artifacts/`。

如果 `registry.npmjs.org` 不可达，可以临时换一个可达的镜像再构建（lockfile 仍校验完整性）：

```sh
DSH_DESKTOP_NPM_REGISTRY=https://registry.npmmirror.com \
  bash tools/build-linux-in-wsl.sh appimage
```

需要额外系统工具：`git`、`curl`、`xz-utils`、`dpkg-dev`、`fakeroot`、`tar`、`xvfb-run`（仅 GUI 冒烟验证）。首次构建需要联网下载 Electron、fpm/AppImage 工具与运行时。

### 直接在一台 Debian/Ubuntu x64 机器上

```sh
bash tools/bootstrap-source.sh
cd upstream/deepseek-harness
pnpm install --frozen-lockfile
pnpm run package:desktop:linux:x64:appimage
pnpm run package:desktop:linux:x64:deb
```

## 3. 验证

```sh
# 不安装，只检查包内容与控制信息
bash tools/verify-deb.sh dist/deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb
bash tools/verify-appimage.sh dist/deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage

# AppImage：解包运行内置 CLI + Xvfb 下启动真实窗口
bash tools/smoke-appimage.sh dist/deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage

# .deb：先由 root 安装（WSL 可用 wsl -u root），再以普通用户执行
bash tools/smoke-installed-deb.sh
# WSL 包装（带 Node 24 PATH，输出到 ~/dsh-for-linux-build/deb-test-output）
bash tools/wsl-smoke-installed.sh
```

验证脚本会重定向 `DSH_HOME`、`XDG_CONFIG_HOME` 等变量到临时目录，不读写真实的 DSH 数据。

## 文件说明

| 文件 | 用途 |
| --- | --- |
| `bootstrap-source.sh` | 克隆固定版本官方源码并应用 Linux 打包补丁 |
| `setup-build-env.sh` | 下载并校验 Node.js Linux x64 压缩包，安装到 `~/.local/share/dsh-for-linux-toolchain`，再安装 pnpm；不需要 sudo |
| `sync-to-wsl.sh` | 完整 rsync `upstream/deepseek-harness` 到 `~/dsh-for-linux-build/src`（排除 `node_modules`、`.desktop-build`），同时同步 `.git` 并恢复文件权限 |
| `sync-changes-to-wsl.sh` | 开发迭代用：先在 Windows 仓库 `git add`，再用 WSL 侧 git 取得改动路径并只 rsync 这些文件 |
| `fix-source-modes.py` | 依据 git 索引恢复 644/755，避免 drvfs 的 0777 进入安装包 |
| `wsl-run.sh` | 加入 Node 24/pnpm 的 PATH、切到构建副本并执行命令，例如 `bash tools/wsl-run.sh pnpm exec vitest run ...` |
| `wsl-pnpm-install.sh` | 在 WSL 构建副本运行 `pnpm install --frozen-lockfile`，依赖 store 位于 `~/.cache/dsh-for-linux/pnpm-store` |
| `build-linux-in-wsl.sh` | 参数 `appimage` 或 `deb`；设置构建缓存并运行对应 `package:desktop:linux:x64:*`，日志写到 `~/dsh-for-linux-build/<format>-build.log` |
| `verify-deb.sh` | 不安装，解包检查 `.deb` 的控制字段、依赖、CLI、desktop 文件、图标、权限和维护脚本 |
| `verify-appimage.sh` | 不安装，校验 ELF/AppImage 魔数、解包内容、AppRun 沙箱探测、内置 CLI、desktop 文件与图标 |
| `check-deb-dependencies.py` | 下载 Debian 12/13、Ubuntu 22.04/24.04 的 amd64 Packages 索引，核对依赖名/替代组是否存在 |
| `smoke-installed-deb.sh` | 安装 `.deb` 后以普通用户验证 CLI、`.desktop` 和隔离 profile 的 GUI 启动 |
| `smoke-appimage.sh` | 解包 AppImage 验证内置 CLI，并用 `--appimage-extract-and-run` 在 Xvfb 下启动真实窗口 |
| `gui-smoke.sh` | 公共 GUI 启动器：默认运行 `/usr/bin/deepseek-harness`，也可用 `DSH_GUI_EXECUTABLE`/`DSH_GUI_EXTRA_ARGS` 指向 AppImage |
| `cdp-capture.mjs` | 通过 loopback CDP 读取页面标题/文本并 `Page.captureScreenshot`；仅用 Node 内置 `fetch`/`WebSocket` |
| `wsl-smoke-installed.sh` | `smoke-installed-deb.sh` 的 WSL 包装，输出到 `~/dsh-for-linux-build/deb-test-output` |
| `wsl-final-checks.sh` | 在 WSL 重跑 3 个聚焦测试文件和文档配对检查，并把真正的退出码写进日志 |
| `wsl-loopback-probe.sh` | 诊断 WSL 防火墙是否允许本机回环 HTTP（本次 UFW 曾默认拒绝 loopback） |
| `wsl-check-installed-deps.sh` | 列出当前主机是否已安装各组 Debian 依赖 |

## 环境注意

- **权限**：`/mnt/d` 上的文件会被 WSL 显示为 0777；务必在 ext4 构建副本中打包。`sync-to-wsl.sh` 已调用 `fix-source-modes.py`，不要删掉这一步。
- **WSL 内存**：构建宿主只有约 7.5 GiB 可见内存时，完整构建/类型检查需要临时 swap（或 `.wslconfig` 给 WSL 配 12 GiB 以上内存）。验证完成后可 `swapoff` 并删除临时 swap 文件。
- **防火墙**：若 `runtime:smoke` 报 `TypeError: fetch failed` 且 `dmesg` 出现 `[UFW BLOCK] ... loopback0 ... DPT=<端口>`，说明本机防火墙拦截了回环。可临时 `ufw allow in on loopback0`，完成后 `ufw --force delete allow in on loopback0`。正常 Ubuntu 桌面默认放行回环。
- **网络**：本次构建时 `registry.npmjs.org` 偶尔超时；`DSH_DESKTOP_NPM_REGISTRY` 可指向可达的 HTTPS registry。Electron 的 checksums 拉取走 GitHub，偶发 `fetch failed` 时可直接重试构建（已下载的归档会复用）。
- **XDG 用户目录**：最小 WSL 没有 `~/.config/user-dirs.dirs`，`xdg-user-dir DOCUMENTS` 返回 `$HOME`，首次启动会提示无法创建默认 Workspace；这是上游行为。冒烟脚本在隔离的 `XDG_CONFIG_HOME` 里模拟了 Documents 目录，真实桌面通常已有该配置，用户也可以点 “Choose workspace”。
- GUI 冒烟会临时加 `--remote-debugging-port` / `--remote-allow-origins`；只用于测试，普通用户从菜单或直接运行 AppImage 不需要这些参数。
