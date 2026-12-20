# 验证记录

本次适配的构建、测试和安装验证都在 Windows 主机的 WSL2 Ubuntu 中完成。

## 环境与源码

- WSL 发行版：Ubuntu 24.04.2 LTS（noble），x86_64
- 内核：`6.18.58.1-microsoft-standard-WSL2`
- CPU / 内存：16 vCPU / 7.4 GiB 可见内存，默认 2 GiB swap
- 工具链：Node.js `v24.24.0`（上游要求 `^24.22.3 || >=26.13.1`）、pnpm `11.28.5`
- 打包工具：electron-builder `26.17.0`，Electron `44.11.5`
- 官方源码：<https://github.com/deepseek-ai/deepseek-harness>，标签 `dsh-v0.3.0-rc.4`（提交 `22a53e17f6b4c38096bfa655da76c46f2f9887b3`）
- 本地适配提交：`418e7ff5c5243c7c867db672ad193721b853bf26`（分支 `feat/linux-deb`，位于 `upstream/deepseek-harness`）
- 构建命令：`pnpm run package:desktop:linux:x64:deb`（等价于 `tsx scripts/package-target.ts linux-x64 --unsigned --format deb`）

为什么用 WSL：Windows 工作区里的 Node/pnpm 与 Linux 目标二进制不匹配，而且 `/mnt/d` 的 drvfs 会把文件权限显示成 0777。真正编译、安装和运行都在 WSL 的 ext4 目录 `~/dsh-for-linux-build/src` 内进行，由 `tools/fix-source-modes.py` 按 git 索引恢复权限。Windows 侧的源码提交与 WSL 内用于构建的提交一致。

## 产物

| 项目 | 值 |
| --- | --- |
| 文件 | `deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb` |
| 大小 | 344,493,860 字节（约 328.5 MiB） |
| SHA-256 | `cfa9bd925f74b5f1d236c262c15be4407784e3f8dd88c277a6df9a667330c19e` |
| Package | `deepseek-harness` |
| Version | `0.3.0~rc.4`（Debian 控制文件版本，semver 中的 `-` 映射为 `~`） |
| Architecture | `amd64` |
| 包内文件数 | 9344（含 `md5sums` 记录） |
| Installed-Size | 1,239,626 KiB（由 dpkg 根据包内容统计） |

产物和校验值见 [dist/](../dist/)，完整控制信息、文件清单校验见 [verify-deb-output.txt](verify-deb-output.txt)。

## 构建与测试结果

### 1. 源码构建

成功构建的日志（因体积原因只摘录关键行，临时 token 已替换为 `<redacted>`）：[build-log-summary.txt](build-log-summary.txt)。

- `run-gates: 10 passed, 0 failed, 0 skipped in 114.87s`：native addon、Host Typert、host compiler、Host bundle、Desktop bundle、client compiler、**host aggregate check**、client aggregate check、Client bundle、Web build 全部通过。
- `desktop runtime: CLI offline plugin installation and removal passed`
- `desktop runtime: packaged Office skills listed and loaded`
- `desktop runtime: DOCX, XLSX, PPTX to PDF, image rendering, conversion, and recalculation passed`
- 运行时冒烟（`prepare:dsh` 阶段）和 electron-builder 之后的 `smoke-packaged-runtime.ts` 都执行了上述 Host/HTTP/插件/Office 检查。
- electron-builder：`target=deb arch=x64`，实际调用 fpm 1.17.0 生成 `.deb`，随后冒烟检查通过，进程退出码为 0。

### 2. 聚焦单测与文档配对

命令（在 WSL 的构建副本中）：

```sh
pnpm exec vitest run \
  apps/desktop/tests/package-target.spec.ts \
  apps/desktop/tests/installer-packaging.spec.ts \
  apps/desktop/tests/package-target-stages.spec.ts
pnpm run verify-translation-pairing apps/desktop/packaging/README.md
```

结果记录在 [final-checks.log](final-checks.log)：

- 3 个测试文件、**88 项通过**（`package-target.spec.ts` 15 项、`package-target-stages.spec.ts` 60 项、`installer-packaging.spec.ts` 13 项）
- `verify-translation-pairing` 退出码 0，修改过的中英文 README 与配对记录一致
- 退出码为 0

新增测试覆盖的内容见 [`apps/desktop/tests/installer-packaging.spec.ts`](../upstream/deepseek-harness/apps/desktop/tests/installer-packaging.spec.ts) 等文件及补丁：

- `--format deb` 的解析、非法格式与其他目标上的拒绝
- deb 配置：`target`、包名、Maintainer、依赖替代组、Recommends、`fpm` 映射
- 将 `DSH_DESKTOP_LINUX_FORMAT=deb` 传入 electron-builder 并继续执行打包后冒烟
- 既有 AppImage / Windows / macOS 测试不回归

### 3. `.deb` 结构检查（不安装）

```sh
bash tools/verify-deb.sh <path>/deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb
```

最终输出 `RESULT: all structural checks passed`，完整记录见 [verify-deb-output.txt](verify-deb-output.txt)。检查项与结果：

- 控制字段：`Package=deepseek-harness`、`Architecture=amd64`、`Homepage=https://deepseek.com/harness`、`Section=devel`；`Recommends` 为空
- 依赖包含：
  - `libgtk-3-0t64 | libgtk-3-0`
  - `libatspi2.0-0t64 | libatspi2.0-0`
  - `libasound2t64 | libasound2`
  - `libcups2t64 | libcups2`
  - `libgbm1`、`libnotify4`、`libnss3`、`libxss1`、`libxtst6`、`xdg-utils`、`libuuid1`、`libsecret-1-0`
- 解包后存在 `resources/app.asar`、`resources/runtime/cli/bin/dsh`、`resources/runtime/primary-runtime/dependencies/node/bin/node`、`resources/apparmor-profile`、`resources/runtime/primary-runtime/runtime.json`
- `/usr/bin/dsh` 存在、权限 755、内容指向 `/usr/bin/deepseek-harness` 和 `resources/runtime/cli/bin/dsh`
- 包内**没有** world-writable 文件；`chrome-sandbox` 在归档中为 0755，由 `postinst` 在用户命名空间不可用时按需改成 4755
- `.desktop`：`Name=DeepSeek Harness`、`Exec="/opt/DeepSeek Harness/deepseek-harness" %U`、`Icon=deepseek-harness`、`StartupWMClass=deepseek-harness`、`MimeType=x-scheme-handler/dsh;`、`Categories=Development;`
- 至少安装了一个 hicolor 应用图标
- `DEBIAN/postinst` 与 `postrm` 存在；`postinst` 包含 chrome-sandbox 配置、AppArmor 处理、`update-desktop-database` 与 `update-mime-database`；`postrm` 不再试图删除现在由 dpkg 拥有的 `/usr/bin/dsh`
- `md5sums` 存在，9344 条
- 另外用 `git apply` 将 [dsh-linux-deb.patch](../dist/dsh-linux-deb.patch) 应用到干净的 `dsh-v0.3.0-rc.4` worktree 成功（12 个文件变更），补丁新增的 `apps/desktop/installer/linux/dsh` 在应用后仍为 755。

### 4. 依赖名跨发行版核对

用 [tools/check-deb-dependencies.py](../tools/check-deb-dependencies.py) 下载并解析了 Debian 12（bookworm）、Debian 13（trixie）、Ubuntu 22.04（jammy）、Ubuntu 24.04（noble）的 amd64 `Packages.xz` 索引，确认所有候选依赖组在四个发行版都有可解析的包名。完整矩阵见 [dependency-matrix.txt](dependency-matrix.txt)。

这只能证明**包名存在**，不能替代在四个发行版中的实际安装测试。

### 5. WSL Ubuntu 24.04 安装与运行验证

所有运行时依赖在该 WSL 中已经安装（`t64` 命名，检查脚本输出全部 `INSTALLED`）。用 root 执行：

```sh
dpkg -i deepseek-harness-0.3.0-rc.4-linux-amd64-unsigned.deb
```

结果：退出码 0，`dpkg-query` 显示 `install ok installed`，版本 `0.3.0~rc.4`。原始输出见 [dpkg-install-output.txt](dpkg-install-output.txt)。

安装后的检查（原始输出见 [smoke-installed-output.txt](smoke-installed-output.txt)）：

| 检查 | 结果 |
| --- | --- |
| `/usr/bin/deepseek-harness` | 符号链接 → `/etc/alternatives/deepseek-harness` → `/opt/DeepSeek Harness/deepseek-harness`，由 `update-alternatives` 管理 |
| `/usr/bin/dsh --version` | 输出 `0.3.0-rc.4` |
| `/usr/bin/dsh --help` | 正常显示 dsh 的 profile 启动帮助（不是系统 npm 版） |
| `desktop-file-validate` | `desktop-file-validate: OK` |
| `xdg-mime query default x-scheme-handler/dsh` | `deepseek-harness.desktop` |
| `dpkg --audit` | 无输出（无半配置/损坏状态） |
| AppArmor 文件 | 本 WSL 未启用 AppArmor，`postinst` 按上游模板跳过安装 `/etc/apparmor.d/deepseek-harness`；脚本存在 |
| GUI 启动 | 以普通用户 `lllcccff` 在 Xvfb 下启动真实 `/usr/bin/deepseek-harness`，约 5–6 秒后从 “Loading plugins…” 进入工作区页面 |

GUI 验证使用隔离的 `DSH_HOME`、`XDG_CONFIG_HOME`、`XDG_CACHE_HOME`、`XDG_STATE_HOME` 临时目录，不读写真实的 DSH profile。Chrome DevTools Protocol 读到的页面状态：

```text
CDP targets:
{"type":"page","title":"DSH Local Build","url":"dsh-app://app/"}
PAGE_STATE {"title":"DSH Local Build","href":"dsh-app://app/","readyState":"complete","text":"DSH Local Build\n0.3.0-rc.4-418e7ff\nNew Session\n...\nDefault workspace\n..."}
```

- 窗口标题和版本号带 `DSH Local Build` / 提交后缀 `418e7ff`，是上游本地构建 profile 的展示；`.deb` 控制版本仍是 `0.3.0~rc.4`。
- 截图：[screenshot-ubuntu2404.png](screenshot-ubuntu2404.png)（1280×793，来自真实 Electron 窗口的 `Page.captureScreenshot`）。
- 窗口未登录、没有发出模型请求；本轮验证只覆盖基础启动、界面加载、默认 Workspace 创建与 CLI 冒烟，没有验收对话/API/登录。

验证脚本在 WSL 的最小化环境中遇到的情况及处理：

1. **UFW 默认拒绝 loopback**：构建中的 runtime smoke 访问 `http://127.0.0.1:<随机端口>` 时被 UFW 丢弃，日志出现 `[UFW BLOCK] ... IN=loopback0 ... DPT=<端口>`。这是该 WSL 的防火墙配置（默认 deny incoming）；临时 `ufw allow in on loopback0` 后 loopback 探测、构建冒烟、安装后 GUI 都通过。测试完成后已删除该临时规则，`ufw status verbose` 恢复为原有的 22 端口规则。
2. **7.5 GiB RAM 偏紧**：构建时临时增加了 4 GiB 与 8 GiB 两个 swap 文件（约 1.35 GB 下载/缓存之外的磁盘余量充足），构建完成后已 `swapoff` 并删除。清理临时 swap 后单独执行 `tsc -p tsconfig.host.json --noEmit` 会被 OOM killer 杀掉（SIGKILL），这不是类型错误；正式构建内的 `host aggregate check` 已在同样的改动上通过（71.85s）。如需在 WSL 里重新构建或单独跑类型检查，请给 WSL 配 12 GiB 以上内存或保留足够 swap（见下节）。
3. **背景 apt 更新占用 dpkg 锁**：测试安装前，`unattended-upgrade --download-only` 长时间占用 `/var/lib/dpkg/lock-frontend`。停止该后台更新进程后 `dpkg -i` 成功；没有删除锁文件。
4. **最小 WSL 没有 XDG 用户目录配置**：`xdg-user-dir DOCUMENTS` 返回 `$HOME`，上游因此不把 `$HOME` 当作文档目录，首次界面会弹 “Unable to create default workspace…”。这是上游对无 Documents 目录环境的既定行为，不是安装包失败。GUI 冒烟脚本在隔离的 `XDG_CONFIG_HOME` 下写入临时 `user-dirs.dirs` 指向 `$WORK_DIR/Documents` 后，页面正常出现并创建了 `Default workspace`；用户也可以直接点 “Choose workspace”。

### 6. 卸载验证

`docs/uninstall-output.txt` 记录了 WSL 中的卸载过程：

- `dpkg -r deepseek-harness` 完成；`/usr/bin/dsh`、`/usr/bin/deepseek-harness`、`/etc/alternatives/deepseek-harness`、`/opt/DeepSeek Harness/` 均已移除。
- dpkg 在 `-r` 后仍保留 `deinstall ok config-files` 状态，随后执行 `dpkg --purge deepseek-harness` 清理，`dpkg-query -W deepseek-harness` 返回未找到。
- 卸载时 `update-alternatives` 打印了一条 “alternative … doesn't exist; removing from list” 警告。这是因为 electron-builder 的上游 `postrm` 在文件移除后清理 alternatives，属于上游模板行为，不影响卸载完成；排查或正式发布时可改用自定义 `afterRemove`。用户数据（真实 `~/.dsh` 和用户配置）没有被测试触碰，也不会随包卸载删除。

## 本轮没有覆盖的内容

- 没有在真实（非 WSL）Debian 12/13、Ubuntu 22.04、Ubuntu 24.04 桌面安装并运行；Debian 12/13 与 Ubuntu 22.04 只做了包索引级依赖核对。最终交付前建议用干净虚拟机各安装一次，重点看 `apt` 依赖解析、GNOME/KDE 应用菜单与 `dsh://` 链接。
- 没有测试真实 Wayland 会话、GPU 加速、音频/麦克风、系统托盘，以及登录、模型 API、对话、插件市场等完整产品流程；内置 Node 的 runtime smoke 已在 Linux 上覆盖 CLI 插件安装/移除与 Office 文档转换。
- 没有测试系统级多用户安装/卸载、与其它 `dsh` 命令来源的冲突、或自动更新（本构建未启用 updater）。
- 没有做代码签名/公证或仓库发布；`-unsigned` 是本地构建，不应作为官方更新包分发。
