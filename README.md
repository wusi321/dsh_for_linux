# DeepSeek Harness 桌面端 Linux（Debian / Ubuntu x64）基础适配

本仓库基于 DeepSeek 官方开源的 [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)（`dsh-v0.3.0-rc.4`）为桌面端补齐 Debian 系 Linux 的 `.deb` 安装包。官方在该版本已有 Electron 桌面壳和 Linux AppImage 构建流程；本次工作在其基础上增加了可重复构建的 `.deb` 目标、Debian 系统集成和验证。

> 这是社区本地适配构建，未走 DeepSeek 官方发布渠道，未做发布签名，未接入自动更新。适合先在同一代 Debian/Ubuntu x64 桌面环境中尝鲜和继续开发。

## 交付物

| 路径 | 说明 |
| --- | --- |
| [dist/deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb](dist/deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb) | 本地未签名 `.deb` 安装包 |
| [dist/SHA256SUMS](dist/SHA256SUMS) | 安装包校验值 |
| [dist/dsh-linux-deb.patch](dist/dsh-linux-deb.patch) | 相对官方 `dsh-v0.3.0-rc.4` 的完整补丁 |
| [upstream/deepseek-harness](upstream/deepseek-harness) | 官方源码的本地检出，分支 `feat/linux-deb` |
| [docs/verification.md](docs/verification.md) | 构建、结构检查、安装与启动验证记录 |
| [tools/](tools) | 可复用的构建、验证和 WSL 辅助脚本 |

## 快速使用

目标：Debian 12/13 或 Ubuntu 22.04/24.04 的 x64 桌面系统。

```sh
sudo apt install ./dist/deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb
```

`apt install ./本地文件.deb` 会为这个新包解析并安装依赖。若使用 `sudo dpkg -i <deb>`，遇到缺少依赖时再执行 `sudo apt-get -f install`。

安装后：

- 应用菜单：**DeepSeek Harness**（`.desktop` 入口）
- `/usr/bin/deepseek-harness`：桌面应用启动器
- `/usr/bin/dsh`：随安装包提供的终端命令，直接使用包内 Electron 运行时和内置 CLI，**不依赖系统的 Node.js、npm 或 pnpm**
- `dsh://` URL scheme 已注册到该应用

```sh
dsh --version        # 查看随包 CLI 版本
deepseek-harness     # 或从应用菜单打开桌面窗口
```

卸载：

```sh
sudo apt remove deepseek-harness      # 要连 dpkg 留下的状态/配置记录一起清理可用 apt purge
```

卸载会由 `dpkg` 移除应用文件、桌面入口、图标和 `/usr/bin/dsh`。建议使用 `sudo apt purge deepseek-harness` 彻底清理包状态。用户数据（例如 `~/.dsh` 下的会话、设置、凭据和插件）不会自动删除；需要时请自行备份后清理。

## 已做的适配

### 1. 新增 `.deb` 构建格式

- 在 [electron-builder-config.mjs](upstream/deepseek-harness/apps/desktop/scripts/electron-builder-config.mjs) 中增加 `deb` 目标与 Debian 元数据。
- 在 [package-target.ts](upstream/deepseek-harness/apps/desktop/scripts/package-target.ts) 中增加 `--format deb`，只允许用于 `linux-x64`，默认仍是原来的 `AppImage`，不会改变现有官方 AppImage 流程。
- 新增命令：

  ```sh
  pnpm run package:desktop:linux:x64:deb
  ```

  它等同于在桌面包目录运行 `tsx scripts/package-target.ts linux-x64 --unsigned --format deb`，产物位于：

  `apps/desktop/.desktop-build/targets/linux-x64/unsigned-artifacts/`

- `.deb` 文件名带 `-unsigned` 后缀，与正式签名产物明确区分。Debian 控制版本会把 semver 的 `0.3.0-rc.4` 记为 `0.3.0~rc.4`，以保证 Debian 版本排序正确。

### 2. Debian 元数据与依赖

- 包名：`deepseek-harness`；架构：`amd64`；Section：`devel`；Priority：`optional`
- Maintainer 使用上游作者信息，Homepage 指向官方产品页 `https://deepseek.com/harness`
- 依赖同时兼容 Debian 12/13 与 Ubuntu 22.04/24.04 的库名（`t64` 过渡前后的名字以 `|` 备选）：

  `libgtk-3-0t64 | libgtk-3-0`、`libnotify4`、`libnss3`、`libxss1`、`libxtst6`、`xdg-utils`、`libatspi2.0-0t64 | libatspi2.0-0`、`libuuid1`、`libsecret-1-0`、`libgbm1`、`libasound2t64 | libasound2`、`libcups2t64 | libcups2`

  已核对 Debian 12/13、Ubuntu 22.04/24.04 的包索引，上述替代组在各发行版均可解析（见 [依赖核对脚本](tools/check-deb-dependencies.py) 与验证记录）。
- 去掉了 electron-builder 默认的过时 `libappindicator3-1` Recommends，不强制安装托盘库。

### 3. 桌面与命令行集成

- `.desktop` 文件、hicolor 图标和 `x-scheme-handler/dsh` 的 `MimeType` 由 electron-builder 生成，并通过 `postinst` 刷新 desktop/mime 数据库。
- 增加 `homepage` 与 `desktopName` 元数据，开启 `linux.syncDesktopName`，让窗口 `StartupWMClass` 与 `.desktop` 名对应（`deepseek-harness`），改善 Linux 桌面/任务栏的窗口归组。
- 新增 [apps/desktop/installer/linux/dsh](upstream/deepseek-harness/apps/desktop/installer/linux/dsh)：作为 `/usr/bin/dsh` 随包安装，定位 `/usr/bin/deepseek-harness` 当前指向的安装目录后执行其 `resources/runtime/cli/bin/dsh`。这样终端用户也能直接使用与桌面端同版本的完整 CLI，不再受系统 npm/Node 版本影响。
- 复用 electron-builder 的 Debian `postinst`：通过 `update-alternatives` 注册 `/usr/bin/deepseek-harness`；根据用户命名空间探测结果配置 `chrome-sandbox`；在支持的 Ubuntu 版本上安装 AppArmor 用户命名空间 profile；正确刷新 MIME 与桌面数据库。
- Linux 上原本就不显示“管理 dsh 命令…”菜单；`.deb` 改为由包直接提供 `/usr/bin/dsh`，不需要用户再从 GUI 建立符号链接。

### 4. 测试

在原有安装包测试中新增覆盖：

- `--format deb` 参数解析、非法格式与非 Linux 目标拒绝
- `.deb` 的 electron-builder 配置（目标、包名、依赖替代、CLI 映射、元数据）
- `package-target` 将 `DSH_DESKTOP_LINUX_FORMAT=deb` 传到 electron-builder 子进程，并保留打包后冒烟检查
- 原有 AppImage/Windows/macOS 配置测试保持通过

验证命令与结果见 [docs/verification.md](docs/verification.md)。

## 从源码构建

### 直接在一台 Debian/Ubuntu x64 机器上

需要：x64 Linux 主机、Node.js `^24.22.3 || >=26.13.1`、pnpm `11.28.5`、git，以及常规 Debian 打包工具（`dpkg-dev`、`fakeroot`、`xz-utils`、`tar`）；首次构建需要联网下载 Electron、运行时和打包工具。建议预留 15 GB 以上磁盘；内存 8 GB 时建议配置 8 GB 以上 swap。

```sh
# 官方源码（与本次使用的版本一致）
git clone --branch dsh-v0.3.0-rc.4 --depth 1 \
  https://github.com/deepseek-ai/deepseek-harness.git
cd deepseek-harness

# 也可直接使用本仓库 upstream/deepseek-harness（已含改动并已提交）
git apply /path/to/dsh_for_linux/dist/dsh-linux-deb.patch

pnpm install --frozen-lockfile
pnpm run package:desktop:linux:x64:deb
```

产物在 `apps/desktop/.desktop-build/targets/linux-x64/unsigned-artifacts/`。构建管线会先编译整个 CLI/Web/Desktop，再准备运行时、执行打包后的运行时冒烟检查，最后生成 `.deb`。

只构建解包目录（不生成安装包）仍可使用既有命令 `pnpm run package:desktop:linux:x64:local -- --dir`。原有 `pnpm run package:desktop:linux:x64` 仍只生成官方流程的 AppImage。

### 在 Windows 上通过 WSL2 构建

本次实际构建使用 WSL2 中的 Ubuntu 24.04 x64 完成；不要求 Windows 侧安装 Node 或 pnpm。在 WSL 里进入本工作区（Windows 路径通常为 `/mnt/d/桌面/dsh_for_linux`）后：

```sh
bash tools/setup-build-env.sh       # 一次性：用户级 Node 24.24.0 + pnpm 11.28.5
bash tools/sync-to-wsl.sh           # 复制到 WSL ext4 构建目录并恢复文件权限
bash tools/wsl-pnpm-install.sh      # 安装冻结的 workspace 依赖
bash tools/build-deb-in-wsl.sh      # 执行 .deb 构建，日志写到 ~/dsh-for-linux-build/deb-build.log
```

辅助脚本：

1. `tools/setup-build-env.sh`：在 WSL 里安装用户级 Node.js 24.24.0（校验 SHA-256）和 pnpm 11.28.5，不需要 sudo。
2. `tools/sync-to-wsl.sh`：把工作区源码复制到 WSL 的 ext4 目录（避免 drvfs 的 0777 权限进入安装包）；`tools/fix-source-modes.py` 按 git 索引恢复权限。
3. `tools/build-deb-in-wsl.sh`：设置 PATH/缓存并运行 `pnpm run package:desktop:linux:x64:deb`，日志写到 `~/dsh-for-linux-build/deb-build.log`。
4. `tools/verify-deb.sh`：不安装即可检查 `.deb` 的元数据、依赖、CLI、桌面入口、权限与维护脚本。

这些脚本通过自身路径定位工作区，不需要额外的链接；它们只是本次开发的便捷工具，不是 DSH 源码构建的必要条件。全部文件与安装后验证脚本见 [tools/README.md](tools/README.md)。

WSL 构建的两个环境注意点（详细记录见 [docs/verification.md](docs/verification.md)）：

- 若本机 UFW 默认拒绝 loopback，构建中的 runtime smoke 访问 `127.0.0.1` 会报 `TypeError: fetch failed`（`dmesg` 可见 `UFW BLOCK ... loopback0`）。临时放行 `loopback0` 后构建，完成后撤销规则即可；普通 Ubuntu 桌面默认放行回环。
- 7.5 GiB 可见内存的 WSL 建议临时增加 swap，或在 `.wslconfig` 中给 WSL 配 12 GiB 以上内存；本次在临时 swap 下完整构建通过。

## 验证摘要

- 改动后的桌面打包相关单测：3 个测试文件、88 项通过
- 修改后的 host TypeScript 类型检查通过
- 实际 `.deb` 的结构/元数据检查通过（`tools/verify-deb.sh`）
- 在 WSL2 Ubuntu 24.04.2 LTS x64 上安装 `.deb`，验证 `/usr/bin/dsh --version`、桌面启动与窗口加载
- 详细原始输出、环境、限制见 [docs/verification.md](docs/verification.md)

## 已知限制 / 后续方向

- 仅 x64（`amd64`）；上游当前也只提供 Linux x64 的构建目标，尚未适配 arm64。
- 这是本地未签名构建，不接入官方更新源、自动更新、COS 发布或网站下载页；正式分发还需签名与仓库托管。
- 已在 WSL2 Ubuntu 24.04 上实测构建和安装；Debian 12/13、Ubuntu 22.04 目前只做了包索引级依赖核对，未在对应真机/虚拟机中逐一安装验收。
- Linux 桌面体验（托盘、Wayland 原生特性、系统输入法等）仍受上游 Electron 壳能力限制；本适配没有修改这些上游行为。
- 若系统里已有其他来源提供的 `/usr/bin/dsh`（例如某个 npm 全局安装），`dpkg` 会报告文件冲突并停止解包。请先处理冲突来源，再安装本包。
- 该包内置的 `dsh` 是桌面端运行时的 CLI 入口；它与 npm 版共享 `~/.dsh` 数据，但不共享可执行依赖。`dsh plugin --profile desktop ...` 用于管理桌面 profile 时，仍需先启动一次桌面端初始化它。

## 上游来源

- 官方仓库：<https://github.com/deepseek-ai/deepseek-harness>
- 使用的标签：`dsh-v0.3.0-rc.4`（提交 `22a53e17f6b4c38096bfa655da76c46f2f9887b3`）
- 官方产品页：<https://deepseek.com/harness>
- 许可证：MIT（见上游仓库 `LICENSE`）
