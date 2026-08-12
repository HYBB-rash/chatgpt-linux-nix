# Linux 上的 ChatGPT / Codex App — Nix 与 NixOS 软件包

中文说明 · [English](README.md)

[![Nix flake check](https://github.com/HYBB-rash/chatgpt-linux-nix/actions/workflows/ci.yml/badge.svg)](https://github.com/HYBB-rash/chatgpt-linux-nix/actions/workflows/ci.yml)
![Linux x86_64](https://img.shields.io/badge/Linux-x86__64-blue)
![Nix flake](https://img.shields.io/badge/Nix-flake-5277C3?logo=nixos)

在 NixOS 或装有 Nix 的其他 Linux 发行版上运行 OpenAI 官方 ChatGPT/Codex 桌面应用的 **Linux 预览构件**。本 flake 打包官方 `chatgpt_amd64.deb`，补齐 Electron 运行库，并修复复用现有 Codex 项目状态时出现的启动崩溃。

**维护者：** [HYBB-rash](https://github.com/HYBB-rash) 本人

> [!IMPORTANT]
> 这是 HYBB-rash 本人维护的自用 Nix 软件包，不是 OpenAI 官方仓库。项目按现状公开，方便有需要的人复用，但不保证及时跟进上游更新或修复问题。构建过程直接从 OpenAI 的 `oaistatic.com` CDN 下载官方预览构件，本仓库不重新分发该二进制。OpenAI 的 [Codex App 公开公告](https://openai.com/index/introducing-the-codex-app/) 目前只说明 macOS 和 Windows 可用，因此请把这个 Linux 构件视为不受官方支持的预览软件。

## 快速运行

```bash
nix run github:HYBB-rash/chatgpt-linux-nix
```

可执行文件名为 `chatgpt`。它会复用 Codex CLI 和 Codex 桌面应用的 `~/.codex` 配置、登录、Skills、插件与项目状态。

## 安装

### Nix profile

```bash
nix profile install github:HYBB-rash/chatgpt-linux-nix
chatgpt
```

固定到已经测试的版本：

```bash
nix profile install github:HYBB-rash/chatgpt-linux-nix/v26.803.81509
```

### Home Manager

在 `flake.nix` 中加入输入：

```nix
inputs.chatgpt-linux-nix = {
  url = "github:HYBB-rash/chatgpt-linux-nix";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

然后在 Home Manager 模块中加入：

```nix
{ inputs, pkgs, ... }:
{
  home.packages = [
    inputs.chatgpt-linux-nix.packages.${pkgs.system}.default
  ];
}
```

如果你的 Home Manager 配置还没有传入 `inputs`，需要通过 `extraSpecialArgs` 传入。

### 通过 overlay 安装到 NixOS

```nix
{ inputs, lib, pkgs, ... }:
{
  nixpkgs.overlays = [ inputs.chatgpt-linux-nix.overlays.default ];
  nixpkgs.config.allowUnfreePredicate = package:
    lib.getName package == "chatgpt";

  environment.systemPackages = [ pkgs.chatgpt ];
}
```

## 软件包内容

- 上游预览版本：`26.803.81509`
- 架构：`x86_64-linux` / AMD64
- 上游构件：[`chatgpt_amd64.deb`](https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_amd64.deb)
- 固定 Nix 哈希：`sha256-qb+Ro2j598Tuo4CCqfuPtGuNAFtxmm13FdLloZgsOOs=`
- 许可证：上游二进制为 unfree；Nix 打包代码采用 MIT

上游地址是滚动的 `latest` 端点。固定哈希保证 flake 可复现，也防止上游替换文件后悄悄改变已有构建。

## 已包含的兼容处理

官方 Debian 预览构件不能直接在 NixOS 上运行。本软件包会：

- 为 Electron 和内置辅助程序修补 ELF 解释器；
- 提供 GTK、NSS、X11、Mesa、PipeWire、Qt 等运行库；
- 加入 `/run/opengl-driver/lib` 以访问 NixOS 图形驱动；
- 提供桌面入口和 `chatgpt` 启动命令；
- 修补应用的 ASAR 归档，让 Git 仓库监视器走恢复模式，不再终止整个应用。

## 这次遇到的启动崩溃

原始预览版看起来已经成功启动：Electron 到达 `ready-to-show`，内置 Codex app server 完成初始化，窗口也显示出来了。但大约 4–8 秒后，主进程以状态码 `132`（`SIGILL`）退出，很容易误判成 CPU 不支持某条指令或显卡驱动问题。

实际排查结果是：

1. 使用全新的 `CODEX_HOME` 时程序稳定；复用现有 `~/.codex` 时稳定复现。
2. 只更换 Chromium 的 `--user-data-dir` 没用。Codex 状态与 Chromium 状态是两套东西。
3. 现有状态保存了多个项目，其中包含一个已经不存在的项目根目录。
4. 崩溃前最后一条关键日志是 `Starting git repo watcher`。
5. core dump 指向 Electron/Node worker 的消息处理和 Node 致命报告路径。这里的 `SIGILL` 是运行时遇到致命错误后主动触发的 trap，不代表 CPU 缺少指令集。
6. 预览版 Git 监视任务在初始化仓库状态时失败。强制使用它已有的恢复路径后，项目仍能通过后备刷新工作，应用不再崩溃。

这个兼容补丁有意保持最小范围，并用精确的 `substituteInPlace --replace-fail` 匹配来保护。如果上游归档结构变化，Nix 构建会直接失败，而不会把补丁静默打到错误位置。

## 已知限制

- 目前只打包 `x86_64-linux`，没有 ARM64 构件。
- Git 仓库变化使用应用的恢复/后备刷新，不使用原生实时监视器，Git 状态刷新可能不那么即时。
- 本仓库不包含桌面应用源码，只包含公开的 Nix 打包表达式；构建时会下载上游二进制。
- 从只读 Nix store 刷新内置插件缓存时，预览版可能输出非致命的权限警告；实测已安装插件仍可加载。
- 已在 NixOS 上验证。装有 Nix 的其他 Linux 发行版理论上可用，但使用专有显卡驱动时可能仍需常规 NixGL 配置。
- 上游预览行为、账号资格和服务可用性可能随时变化。

## 排障

### 仍然一启动就退出

先确认当前命令确实指向本软件包：

```bash
readlink -f "$(command -v chatgpt)"
```

在终端中启动，确认日志出现 `Git repo watcher using recovery mode`。如果 `PATH` 中先找到其他 `chatgpt` 软件包，请移除旧包或调整顺序。

### 使用隔离状态测试

下面的诊断不会修改正常 Codex 状态，但启动后需要重新登录：

```bash
mkdir -p /tmp/chatgpt-clean/codex-home /tmp/chatgpt-clean/user-data
CODEX_HOME=/tmp/chatgpt-clean/codex-home \
  chatgpt --user-data-dir=/tmp/chatgpt-clean/user-data
```

如果隔离启动正常、普通启动失败，请提交 issue，并附上终端输出和发行版信息。不要上传 `auth.json`、令牌或私有项目/会话文件内容。

### 在本地检查 flake

```bash
git clone https://github.com/HYBB-rash/chatgpt-linux-nix.git
cd chatgpt-linux-nix
nix flake check
nix run .
```

## 更新预览版本

OpenAI 下载地址会滚动更新。升级时不能只改哈希，应重新检查 Debian 软件包：

1. 用 `nix store prefetch-file --json URL` 预取当前构件。
2. 检查 Debian 元数据，更新 `package.nix` 中的 `version` 和 `hash`。
3. 重新核对所有需要修补的辅助程序和共享库依赖。
4. 确认 ASAR 中的监视器补丁仍能精确匹配，而且仍有必要。
5. 运行 `nix flake check`，再分别用全新状态和现有 Codex 状态启动测试。

欢迎提交 PR；请同时附上上游版本、哈希、构建结果和运行测试记录。

### 自动更新 PR

`Check for upstream ChatGPT Linux preview updates` 工作流会按 GitHub Actions 的尽力调度机制，每 15 分钟检查一次上游 HTTP `ETag`。发现构件变化后会：

1. 下载新版 Debian 软件包，并校验包名和架构；
2. 读取 Debian 版本并计算 Nix SHA-256 哈希；
3. 更新 `package.nix` 以及文档中的版本元数据；
4. 运行 `nix flake check --print-build-logs`；
5. 创建或刷新 `automation/update-chatgpt` PR。

工作流绝不会自动合并 PR。构建失败会记录在 PR 中，同时让更新任务失败。Nix 构建成功仍不能证明 Electron 图形界面可正常运行，因此合并前仍需人工做运行测试。GitHub 定时任务可能延迟，15 分钟是轮询目标，不是时效保证。

## 安全与商标

本软件包不会修改 OpenAI 登录、沙箱、网络行为或遥测。运行不受信任的更新前，请先检查 `package.nix`。ChatGPT、Codex 和 OpenAI 是 OpenAI 的商标；本项目与 OpenAI 无隶属或背书关系。

## 许可证

Nix 打包代码采用 [MIT License](LICENSE)。下载的 OpenAI 应用仍受其上游条款约束。
