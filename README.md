<div align="center">

# DeepSeek Harness · Linux 桌面端

把 [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) 的完整桌面体验带到 Linux。<br>
基于官方 `dsh-v0.3.0-rc.4`，提供 **AppImage** 与 **.deb** 两种 x86_64 安装包。

[![License](https://img.shields.io/badge/license-MIT-16a34a?style=flat-square)](LICENSE)
[![DSH](https://img.shields.io/badge/DSH-v0.3.0--rc.4-6d28d9?style=flat-square)](https://github.com/deepseek-ai/deepseek-harness/releases/tag/dsh-v0.3.0-rc.4)
[![Platform](https://img.shields.io/badge/platform-Linux%20x86__64-2563eb?style=flat-square)](#系统要求)
[![Format](https://img.shields.io/badge/package-AppImage%20%7C%20.deb-f59e0b?style=flat-square)](#选择安装包)

</div>

> 这是社区维护的 Linux 打包适配，**不是 DeepSeek 官方发布**。当前包为本地未签名构建，不接入官方更新源或发布渠道。

![DeepSeek Harness 桌面窗口（AppImage，Ubuntu 24.04 WSL）](docs/assets/screenshot-appimage-ubuntu2404.png)

## 亮点

- **一个包就是完整软件**：Electron 桌面壳、Web UI、内置 Node.js / Python / pnpm 和全部运行时依赖都在包内，不需要系统 Node.js、npm 或 pnpm。
- **通用 AppImage**：单文件、免安装，可放在任意目录或 U 盘运行；保留上游 AppRun 的用户命名空间探测与 Chromium 沙箱回退。
- **原生 `.deb`**：提供应用菜单、图标、`dsh://` 注册和终端命令，依赖同时兼容 `t64` 过渡前后的 Debian/Ubuntu 库名。
- **可复现构建**：官方源码固定版本 + 单一补丁 + 构建/验证脚本 + 原始验证记录。

## 选择安装包

本地构建产物位于 `dist/`（大体积二进制不提交到 Git；校验值在 [dist/SHA256SUMS](dist/SHA256SUMS)）：

| 格式 | 文件 | 适合 |
| --- | --- | --- |
| **AppImage** | `deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage`<br>410,812,055 字节 · SHA-256 `6aee8c19…0abfe` | 想直接运行、不安装系统包；或在多个发行版间便携携带 |
| **.deb** | `deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb`<br>344,493,860 字节 · SHA-256 `cfa9bd92…0c19e` | Debian 12/13、Ubuntu 22.04/24.04；需要应用菜单与 `/usr/bin/dsh` |

### AppImage

```sh
chmod +x deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage
./deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage
```

- 如果系统不支持 FUSE 挂载（或没有 `libfuse2`），用 `--appimage-extract-and-run` 从临时目录运行：

  ```sh
  ./deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage --appimage-extract-and-run
  ```

- AppImage 不写入系统目录，也不会自动创建应用菜单项。需要菜单项时，可使用 AppImageLauncher 等工具，或改装 `.deb`。
- AppImage 内的 CLI 可以从解包目录使用：

  ```sh
  ./deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage --appimage-extract
  ./squashfs-root/resources/runtime/cli/bin/dsh --version
  ```

### Debian / Ubuntu `.deb`

```sh
sudo apt install ./deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb
```

`apt install ./本地文件.deb` 会自动解析并安装依赖。也可以 `sudo dpkg -i <deb>`，缺少依赖时再执行 `sudo apt-get -f install`。

安装后：

| 入口 | 说明 |
| --- | --- |
| 应用菜单 **DeepSeek Harness** | `.desktop` 入口（`StartupWMClass=deepseek-harness`） |
| `/usr/bin/deepseek-harness` | 由 `update-alternatives` 管理的桌面启动器 |
| `/usr/bin/dsh` | 随包内置的终端 CLI，**不依赖系统的 Node.js / npm / pnpm** |
| `dsh://` | 已注册到 `x-scheme-handler/dsh` |

```sh
dsh --version
sudo apt purge deepseek-harness   # 卸载；用户数据 ~/.dsh 等需要自行备份/清理
```

> 如果系统里已有其他来源的 `/usr/bin/dsh`，`dpkg` 会报告文件冲突；请先处理冲突来源。

## 已做的适配

- **Linux 打包格式**：桌面打包脚本支持 `--format appimage` 与 `--format deb`；既有官方 AppImage 流程保持默认，新增 AppImage 与 deb 的专用本地构建脚本。
- **Debian 元数据**：包名 `deepseek-harness`，`amd64`，Section `devel`，Homepage 指向官方产品页；移除过时的 `libappindicator3-1` Recommends。
- **依赖兼容**：`libgtk-3-0t64 | libgtk-3-0`、`libatspi2.0-0t64 | libatspi2.0-0`、`libasound2t64 | libasound2`、`libcups2t64 | libcups2` 等替代组，另有 `libnotify4`、`libnss3`、`libxss1`、`libxtst6`、`xdg-utils`、`libuuid1`、`libsecret-1-0`、`libgbm1`。
- **桌面集成**：`.desktop` 文件、hicolor 图标、`dsh://` URL 方案；增加 `desktopName` / `syncDesktopName` 让 `StartupWMClass` 正确归组窗口；守卫脚本来自 electron-builder 的 Debian `postinst`（AppArmor、chrome-sandbox、desktop/mime 数据库刷新）。
- **CLI 集成**：`.deb` 直接安装 `/usr/bin/dsh`（定位桌面启动器后复用包内 CLI）；AppImage 用上游 `AppRun` 启动，内置 CLI 在解包目录的 `resources/runtime/cli/bin/dsh`。
- **测试**：新增 `--format deb` 解析、deb 元数据/依赖/CLI 映射、`DSH_DESKTOP_LINUX_FORMAT` 传递、已有平台回归测试；中英文打包文档同步并更新配对记录。

## 从源码构建

### 系统要求

- x86_64 Linux，或 Windows 上的 WSL2 Ubuntu（本次实际使用 Ubuntu 24.04.2 LTS）
- Node.js `^24.22.3 || >=26.13.1`、pnpm `11.28.5`（`tools/setup-build-env.sh` 会安装用户级 Node 24.24.0 与 pnpm 11.28.5）
- 常规打包工具：`git curl tar xz-utils dpkg-dev fakeroot`；GUI 冒烟需要 `xvfb-run`
- 首次构建需联网；建议 15 GB 以上可用磁盘、12 GiB 以上内存（7.5 GiB WSL 构建时需临时 swap）

### 在 WSL2 中（本次使用的路径）

在 WSL 的 Ubuntu 中进入本仓库目录（Windows 路径通常为 `/mnt/d/桌面/dsh_for_linux`）：

```sh
# 1) 获取官方源码（dsh-v0.3.0-rc.4）并应用补丁 -> upstream/deepseek-harness
bash tools/bootstrap-source.sh

# 2) 用户级 Node 24 + pnpm（一次性）
bash tools/setup-build-env.sh

# 3) 复制到 WSL 的 ext4 目录并恢复文件权限，安装冻结依赖
bash tools/sync-to-wsl.sh
bash tools/wsl-pnpm-install.sh

# 4) 生成两种包（产物在 ~/dsh-for-linux-build/src/apps/desktop/.desktop-build/targets/linux-x64/unsigned-artifacts/）
bash tools/build-linux-in-wsl.sh appimage
bash tools/build-linux-in-wsl.sh deb
```

如果 `registry.npmjs.org` 不可达，可以指定可达的 HTTPS registry：

```sh
DSH_DESKTOP_NPM_REGISTRY=https://registry.npmmirror.com bash tools/build-linux-in-wsl.sh appimage
```

### 在 Debian / Ubuntu 上直接构建

```sh
bash tools/bootstrap-source.sh
cd upstream/deepseek-harness
pnpm install --frozen-lockfile
pnpm run package:desktop:linux:x64:appimage
pnpm run package:desktop:linux:x64:deb
```

只生成解包目录可以用既有的 `pnpm run package:desktop:linux:x64:local -- --dir`。更多脚本说明与环境注意点见 [tools/README.md](tools/README.md)。

## 仓库结构

```text
.
├── README.md                      本说明
├── LICENSE                        MIT（与上游一致）
├── dist/
│   ├── SHA256SUMS                 产物校验值（入库）
│   ├── dsh-linux-packages.patch   相对官方 dsh-v0.3.0-rc.4 的补丁（入库）
│   └── …AppImage / …deb           本地构建产物（不入 Git）
├── docs/
│   ├── verification.md            构建、结构与运行验证记录
│   ├── assets/                    实际窗口截图
│   └── evidence/                  分格式的原始验证日志
├── tools/                         构建、同步、验证与诊断脚本
└── upstream/                      官方源码 checkout（由 bootstrap-source.sh 获取，不入 Git）
```

## 验证摘要

| 项目 | 结果 |
| --- | --- |
| 源码构建 | `run-gates: 10 passed`，包含 host/client 类型检查、bundle 与 Web 构建 |
| 运行时冒烟 | CLI 离线插件安装/移除、Office 技能加载、DOCX/XLSX/PPTX 转 PDF、图片/转换/重算均通过 |
| 聚焦测试 | 3 个测试文件、88 项通过；文档配对检查通过 |
| AppImage | 结构检查通过；内置 CLI 返回 `0.3.0-rc.4`；Xvfb 中真实窗口加载、创建 `Default workspace`；直接 FUSE 启动亦能启动 Host |
| `.deb` | 结构检查通过；WSL Ubuntu 24.04 中 `dpkg -i`、`dsh --version`、`xdg-mime` 注册、GUI 加载与卸载清理通过 |
| Ubuntu 24.04 x86 独立验收 | 用户反馈：安装、打开、调用、登录均正常 |

完整证据、逐项输出、环境和例外处理见 [docs/verification.md](docs/verification.md)。截图：[AppImage](docs/assets/screenshot-appimage-ubuntu2404.png)、[.deb](docs/assets/screenshot-deb-ubuntu2404.png)。

## 已知限制

- 仅支持 x86_64；尚未适配 arm64。
- 未签名；不提供自动更新、发布渠道或 COS 上传。正式分发前仍需签名与发布方案。
- AppImage 没有单独重测登录、模型调用与插件对话；这些操作由用户在 Ubuntu 24.04 的 `.deb` 验收中确认。AppImage 与 `.deb` 使用同一份运行时载荷。
- Debian 12/13、Ubuntu 22.04 目前只做了 amd64 包索引级依赖核对；未逐一在这些系统真机安装。Ubuntu 24.04 有用户独立验收与本仓库 WSL 验证。
- 没有覆盖真实 Wayland 会话、GPU/音频/麦克风、系统托盘、GNOME/KDE 菜单点击和 `dsh://` 端到端回调。
- AppImage 的菜单集成和终端命令需要用户自行使用 AppImageLauncher 或解包；需要开箱即用的系统集成时请使用 `.deb`。

## 上游来源与许可证

- 官方仓库：<https://github.com/deepseek-ai/deepseek-harness>（标签 `dsh-v0.3.0-rc.4`，提交 `22a53e17f6b4c38096bfa655da76c46f2f9887b3`）
- 官方产品页：<https://deepseek.com/harness>
- 本仓库的适配代码与官方 DSH 同为 **MIT** 许可证，见 [LICENSE](LICENSE)。
