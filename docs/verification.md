# 验证记录

本页汇总 DSH Linux 桌面适配的构建、结构、安装与启动验证；原始输出和截图在 [evidence/](evidence/) 与 [assets/](assets/)。

## 环境与源码

| 项目 | 值 |
| --- | --- |
| 构建环境 | Windows 主机上的 WSL2：Ubuntu 24.04.2 LTS (noble)，x86_64，内核 `6.18.58.1-microsoft-standard-WSL2` |
| 资源 | 16 vCPU；7.4 GiB 可见内存 + 默认 2 GiB swap；构建期间临时增加了 swap，完成后已移除 |
| 工具链 | Node.js `v24.24.0`、pnpm `11.28.5`、electron-builder `26.17.0`、Electron `44.11.5` |
| 官方源码 | <https://github.com/deepseek-ai/deepseek-harness>，标签 `dsh-v0.3.0-rc.4`，提交 `22a53e17f6b4c38096bfa655da76c46f2f9887b3` |
| 适配提交 | 本地 `feat/linux-packages` 的 `1a3ce3f387b31af74c82da00867eaa6ff2adc398`；补丁见 [dist/dsh-linux-packages.patch](../dist/dsh-linux-packages.patch) |
| 独立验收 | 用户切换到 x86 Ubuntu 24.04 后自行确认：**安装、打开、调用和登录均正常**（用户反馈，2026-12-21） |

`.deb` 在增加 AppImage 脚本之前由适配提交 `418e7ff5…` 构建；`1a3ce3f3…` 相对它只增加了 `package:desktop:linux:x64:appimage` / `package:linux:x64:appimage` 两条脚本和文档文字，产品运行时代码没有变化。因此保留用户已经实测过的 `.deb` 不改动。`.AppImage` 由 `1a3ce3f3…` 构建，界面上显示的构建标识为 `0.3.0-rc.4-1a3ce3f`。

## 产物

| 项目 | AppImage | `.deb` |
| --- | --- | --- |
| 文件 | `deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage` | `deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb` |
| 大小 | 410,812,055 字节（约 391.8 MiB） | 344,493,860 字节（约 328.5 MiB） |
| SHA-256 | `6aee8c197b26006431e20b0677bfa0f8c111a4f8649556342fc78c2f76a0abfe` | `cfa9bd925f74b5f1d236c262c15be4407784e3f8dd88c277a6df9a667330c19e` |
| 格式/架构 | AppImage type 2，ELF 64-bit x86-64 | Debian package，`amd64` |
| 包内文件数 | 9348 | 9344（含 `md5sums` 记录） |
| 控制版本 | `.desktop` 中 `X-AppImage-Version=0.3.0-rc.4` | `0.3.0~rc.4`（Debian 版本映射） |

两个文件都在 [dist/](../dist)（大文件不入 Git，校验值见 [dist/SHA256SUMS](../dist/SHA256SUMS)）。

## AppImage

### 构建

命令（在 WSL 构建副本）：

```sh
# 官方源码根目录
pnpm run package:desktop:linux:x64:appimage
# 或桌面包目录
pnpm run package:linux:x64:appimage
# 底层等价调用：tsx scripts/package-target.ts linux-x64 --unsigned --format appimage
```

- 构建管线：`run-gates: 10 passed, 0 failed, 0 skipped`（native addon、Host Typert、host/client compiler、Host/Desktop/Client bundle、host/client aggregate check、Web build）；随后完成运行时组装与冒烟。
- 运行环境相关：`prepare:dsh` 里通过 `DSH_DESKTOP_NPM_REGISTRY=https://registry.npmmirror.com` 使用可达的 npm 镜像（`registry.npmjs.org` 当时连续超时）；首次重试期间 `prepare:runtime` 曾出现一次 `TypeError: fetch failed`，重试后正常完成。详见[环境问题记录](#环境问题与处理)。
- electron-builder：`target=AppImage arch=x64`，下载 `appimage-tools-runtime-20251108.tar.gz`，写出 `deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage`；打包后的 `smoke-packaged-runtime.ts` 再次通过 Host、插件安装/移除和 Office 验证。
- 关键日志：[evidence/appimage/build-log-summary.txt](evidence/appimage/build-log-summary.txt)（临时 token 已替换为 `<redacted>`）。

### 结构检查

```sh
bash tools/verify-appimage.sh dist/deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage
```

输出 `RESULT: all AppImage structural checks passed`，完整输出见 [evidence/appimage/verify-output.txt](evidence/appimage/verify-output.txt)。检查结果：

- 文件为 ELF 64-bit x86-64、`AppImage type 2`（`AI\x02`）魔数，带可执行权限
- AppImage 自带运行时解包成功，包含 `AppRun`、`deepseek-harness`、`resources/app.asar`、内置 Node、运行时清单、`resources/runtime/cli/bin/dsh`（755）
- AppRun 保留用户命名空间探测和 `--no-sandbox` 回退
- 内嵌 CLI 输出 `0.3.0-rc.4`
- `.desktop`：`Name=DeepSeek Harness`、`Exec=AppRun %U`、`StartupWMClass=deepseek-harness`、`MimeType=x-scheme-handler/dsh;`、`Categories=Development;`、`Icon=deepseek-harness`
- 根目录图标 `deepseek-harness.png → usr/share/icons/hicolor/1024x1024/apps/deepseek-harness.png`（目标非空）
- 没有 world-writable 文件

### 运行

```sh
bash tools/smoke-appimage.sh dist/deepseek-harness-0.3.0-rc.4-linux-x86_64-unsigned.AppImage
```

脚本用普通用户把 AppImage 解包运行内置 CLI，再在 Xvfb 中以隔离 profile 启动真实 GUI（`--appimage-extract-and-run` 方式）。关键结果：

- `resources/runtime/cli/bin/dsh --version` → `0.3.0-rc.4`；`--help` 正常
- 页面约 10 秒后从 “Loading plugins…” 进入工作区；CDP 读取到的页面文本包含：
  - `DSH Local Build`
  - `0.3.0-rc.4-1a3ce3f`
  - `Default workspace`
- 截图：[assets/screenshot-appimage-ubuntu2404.png](assets/screenshot-appimage-ubuntu2404.png)（1280×793，来自真实 Electron 窗口）
- 证据：[evidence/appimage/smoke-output.txt](evidence/appimage/smoke-output.txt)、[evidence/appimage/gui-cdp.txt](evidence/appimage/gui-cdp.txt)

另外，在当前 WSL 中直接通过 FUSE 挂载运行 AppImage（不使用 extract-and-run）也能启动：运行 30 秒后被 `timeout` 结束（exit 124），日志出现 `dsh web: http://127.0.0.1:…`，说明运行时和 Host 已启动。日志见 [evidence/appimage/direct-launch.log](evidence/appimage/direct-launch.log)。该测试只验证了启动成功，没有替代交互式桌面验收。

**没有单独重测 AppImage 的登录、模型调用和插件对话**；本轮对 AppImage 的验证范围是内嵌 CLI、结构、真实窗口加载与基础启动。登录/调用由用户在 `.deb` 的 Ubuntu 24.04 验收中确认。

## Debian / Ubuntu `.deb`

### 构建与结构

```sh
pnpm run package:desktop:linux:x64:deb
bash tools/verify-deb.sh dist/deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb
```

- 原构建通过 `run-gates: 10 passed` 及全部 runtime / packaged 冒烟；关键日志见 [evidence/deb/build-log-summary.txt](evidence/deb/build-log-summary.txt)。
- `verify-deb.sh` 输出 `RESULT: all structural checks passed`；完整字段、依赖、CLI、维护脚本、权限清单见 [evidence/deb/verify-output.txt](evidence/deb/verify-output.txt)。
- 关键字段：`Package=deepseek-harness`、`Architecture=amd64`、`Version=0.3.0~rc.4`、`Section=devel`、`Homepage=https://deepseek.com/harness`、`Recommends` 为空。
- 依赖替代组：`libgtk-3-0t64 | libgtk-3-0`、`libatspi2.0-0t64 | libatspi2.0-0`、`libasound2t64 | libasound2`、`libcups2t64 | libcups2`，以及 `libnotify4`、`libnss3`、`libxss1`、`libxtst6`、`xdg-utils`、`libuuid1`、`libsecret-1-0`、`libgbm1`。
- `.desktop`：`Exec="/opt/DeepSeek Harness/deepseek-harness" %U`、`StartupWMClass=deepseek-harness`、`MimeType=x-scheme-handler/dsh;`、`Icon=deepseek-harness`。
- `postinst` 保留 electron-builder 的 sandbox/AppArmor/desktop 数据库处理；`/usr/bin/deepseek-harness` 由 update-alternatives 管理；`/usr/bin/dsh` 为包内文件，权限 755。
- 包内没有 world-writable 文件；默认 `chrome-sandbox` 为 0755（仅在用户命名空间探测失败时由 `postinst` 改为 4755）。

用 [tools/check-deb-dependencies.py](../tools/check-deb-dependencies.py) 解析了 Debian 12/13、Ubuntu 22.04/24.04 的 amd64 `Packages` 索引，所有依赖组在四个发行版均可解析，矩阵见 [evidence/source/dependency-matrix.txt](evidence/source/dependency-matrix.txt)。这只能证明包名存在，不等于在四个系统都实际安装过。

### 在 WSL Ubuntu 24.04 中安装、运行、卸载

用 root 执行 `dpkg -i …deb` 退出码 0；`dpkg-query` 显示 `0.3.0~rc.4 amd64 install ok installed`。原始输出见 [evidence/deb/install-output.txt](evidence/deb/install-output.txt)。

| 检查 | 结果 |
| --- | --- |
| `/usr/bin/deepseek-harness` | `update-alternatives` → `/opt/DeepSeek Harness/deepseek-harness` |
| `/usr/bin/dsh --version` | `0.3.0-rc.4` |
| `desktop-file-validate` | `desktop-file-validate: OK` |
| `xdg-mime query default x-scheme-handler/dsh` | `deepseek-harness.desktop` |
| `dpkg --audit` | 无输出 |
| GUI | 普通用户在 Xvfb + 隔离 profile 下约 5–6 秒加载进入工作区，出现 `Default workspace` |
| AppArmor | 测试 WSL 未启用 AppArmor（`apparmor_status --enabled` 退出码 1），所以 `postinst` 跳过 `/etc/apparmor.d/deepseek-harness`；安装包内 profile 存在 |

GUI 证据：[assets/screenshot-deb-ubuntu2404.png](assets/screenshot-deb-ubuntu2404.png)、[evidence/deb/smoke-installed-output.txt](evidence/deb/smoke-installed-output.txt)、[evidence/deb/gui-cdp.txt](evidence/deb/gui-cdp.txt)。这次 WSL 的界面显示 `0.3.0-rc.4-418e7ff`（对应上面说明的构建提交）。

卸载：`dpkg -r deepseek-harness` 移除了 `/usr/bin/dsh`、`/usr/bin/deepseek-harness`、`/etc/alternatives/deepseek-harness` 和 `/opt/DeepSeek Harness/`；之后用 `dpkg --purge` 清理 `config-files` 状态，`dpkg-query` 不再找到该包。`dpkg -r` 时 `update-alternatives` 会打印“目标已不存在，从列表移除”的警告，这是 electron-builder 默认 `postrm` 的行为，不影响移除；卸载输出和恢复检查见 [evidence/deb/uninstall-output.txt](evidence/deb/uninstall-output.txt)。

## 单测与类型检查

修改后的打包测试（`package-target.spec.ts`、`installer-packaging.spec.ts`、`package-target-stages.spec.ts`）：**3 个文件，88 项通过**；`verify-translation-pairing apps/desktop/packaging/README.md` 退出码 0。记录见 [evidence/source/final-checks.log](evidence/source/final-checks.log)。

构建管线中的 `run-gates` 包含完整的 host TypeScript aggregate check，并在 AppImage 构建中通过（见 [build-log-summary](evidence/appimage/build-log-summary.txt)）。注意：清理临时 swap 后单独运行 `tsc -p tsconfig.host.json --noEmit` 在 7.5 GiB WSL 中会被 OOM killer 结束（SIGKILL）；这是内存问题，不是类型错误。需要单独跑类型检查时请提供更多内存/swap。

本次测试覆盖的源码改动：`--format deb|appimage` 参数解析与限制、deb 配置/依赖/CLI 映射、`DSH_DESKTOP_LINUX_FORMAT` 传递、既有 AppImage/Windows/macOS 配置回归、中英文 README 配对。补丁应用检查：`git apply` 到干净的 `dsh-v0.3.0-rc.4` worktree 成功，12 个文件、`apps/desktop/installer/linux/dsh` 模式为 755。

## 已知限制与未覆盖

- 仅 x86_64（Debian `amd64` / AppImage `x86_64`）；没有 arm64 构建。
- 两者都是本地未签名构建；不接入自动更新、发布渠道、COS 或网站下载页。
- AppImage 不自动创建菜单项/系统命令；需要内置 CLI 时先 `./…AppImage --appimage-extract`，或使用 `.deb` 的 `/usr/bin/dsh`。AppImage 没有单独重测登录/模型调用。
- Debian 12/13、Ubuntu 22.04 只做了包索引级依赖核对；Ubuntu 24.04 的完整实机验收来自用户反馈，以及本页的 WSL 构建/安装/启动验证。
- 未覆盖真实 Wayland 会话、GPU/音频/麦克风、系统托盘、多用户安装、GNOME/KDE 菜单点击、`dsh://` 的实际浏览器回调；这些不影响本轮基础包结构与启动验证的结论。
- `.deb` 与系统已有的其他 `/usr/bin/dsh` 来源可能文件冲突，安装前需先处理。
- 未做发布签名/仓库发布/自动化发布流水线。

## 环境问题与处理

1. **UFW 默认拒绝 loopback**：首次 deb 构建的 runtime smoke 访问 `http://127.0.0.1:<随机端口>` 被 UFW 丢弃（`dmesg` 可见 `[UFW BLOCK] ... IN=loopback0 ... DPT=…`）。临时加入 `ufw allow in on loopback0` 后回环探测、构建冒烟和 GUI 都通过；验证完成后恢复原规则（仅保留 22 端口）。
2. **npm registry 不可达**：AppImage 构建期间 `registry.npmjs.org` 连续超时，已按工具帮助使用 `DSH_DESKTOP_NPM_REGISTRY=https://registry.npmmirror.com`（包完整性仍按 lockfile 校验）；随后成功完成。首次重试前在 `prepare:runtime` 有一次 `TypeError: fetch failed`（该阶段 `@electron/get` 会向 GitHub 拉取 `SHASUMS256.txt`，可能是瞬时网络问题），再次构建即通过。
3. **WSL 内存**：7.5 GiB 内存下完整构建和类型检查使用临时 swap（4 GiB + 8 GiB，构建结束后 `swapoff` 并删除）；不改变宿主配置。`swapoff` 后的独立 `tsc --noEmit` 会被 OOM 结束，详见上文。
4. **XDG 用户目录缺失**：最小 WSL 没有 `~/.config/user-dirs.dirs`，`xdg-user-dir DOCUMENTS` 返回 `$HOME`，上游不把 `$HOME` 当作文档目录，首次界面会提示无法创建默认 Workspace。冒烟脚本在隔离的 `XDG_CONFIG_HOME` 里写入临时 `user-dirs.dirs` 指向 `$WORK_DIR/Documents`，之后出现 `Default workspace`；真实桌面通常已有该配置，用户也可点 “Choose workspace”。
5. **背景 apt 更新占用 dpkg 锁**：在安装 deb 前，`unattended-upgrade --download-only` 长时间占用 `/var/lib/dpkg/lock-frontend`；停止该后台进程后 `dpkg -i` 成功，没有删除锁文件。验证结束后未留下测试包。
6. **测试脚本自身问题**：首次 GUI 冒烟时 `cdp-capture.mjs` 在截图后因 keep-alive 套接字没有退出，改为显式 `process.exit` 后正常；`verify-appimage.sh` 最初误要求 AppImage 包含仅 deb 使用的 `resources/apparmor-profile`，并以 `-type f` 查找图标而漏掉根目录符号链接；已按真实 AppImage 布局修正并复跑通过。这些属于验证脚本修正，不涉及产品改动。
