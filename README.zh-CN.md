# [不再维护] Linux 上的 ChatGPT / Codex Desktop — Nix 与 NixOS

中文说明 · [English](README.md)

![状态：不再维护](https://img.shields.io/badge/状态-不再维护-red)
![Linux x86_64](https://img.shields.io/badge/Linux-x86__64-blue)
![Nix flake](https://img.shields.io/badge/Nix-flake-5277C3?logo=nixos)

> [!WARNING]
> 这个自用软件包已经不再维护。我现在已经改用
> [ilysenko/codex-desktop-linux](https://github.com/ilysenko/codex-desktop-linux)，
> 它原生支持 NixOS 和 Home Manager。本仓库的定时更新已经移除，不再保证跟进上游
> 版本、修复问题或提供支持；OpenAI 更换滚动 Linux 构件后，归档包也可能无法继续构建。

本仓库仅保留为我原先给 OpenAI ChatGPT/Codex Linux 桌面预览版制作 Nix 包的历史归档。
它不是 OpenAI 官方仓库，也不包含桌面应用源码。

## 推荐的替代包

在 NixOS 或其他装有 Nix 的 Linux 系统上直接运行仍在维护的社区包：

```bash
nix run github:ilysenko/codex-desktop-linux
```

Home Manager 可以加入替代包的 flake，并直接导入它提供的原生模块：

```nix
{
  inputs.codex-desktop-linux.url =
    "github:ilysenko/codex-desktop-linux";

  outputs = { nixpkgs, home-manager, codex-desktop-linux, ... }: {
    homeConfigurations.your-user = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        codex-desktop-linux.homeManagerModules.default
        { programs.codexDesktopLinux.enable = true; }
      ];
    };
  };
}
```

替代包的命令名是 `codex-desktop`。NixOS 模块、可选功能、ARM64 支持和当前更新方式请看
[社区包的 Nix 文档](https://github.com/ilysenko/codex-desktop-linux/blob/main/docs/nix.md)。
不要同时运行归档的 `chatgpt` 和新的 `codex-desktop`，两者共用上游 `Codex` 用户配置。

## 归档包信息

- 最后打包的上游预览版本：`26.803.81509`
- 架构：`x86_64-linux` / AMD64
- 上游构件：OpenAI 滚动更新的 `chatgpt_amd64.deb`
- 固定 Nix 哈希：`sha256-qb+Ro2j598Tuo4CCqfuPtGuNAFtxmm13FdLloZgsOOs=`
- 归档命令名：`chatgpt`
- 许可证：上游二进制为 unfree；Nix 打包代码采用 MIT

这个 flake 直接下载 OpenAI 官方二进制，不重新分发它；构建时修补 ELF 解释器、补齐
NixOS 所需 Electron 运行库、安装桌面入口，并应用一个范围很窄的启动兼容补丁。由于
上游地址是滚动的 `latest` 端点，远端文件变化后，归档的固定输出构建可能直接失败。

## 启动崩溃排查记录

原始预览版看起来已经成功启动：Electron 到达 `ready-to-show`，内置 Codex app server
完成初始化，窗口也显示出来了。但大约 4–8 秒后，主进程以状态码 `132`（`SIGILL`）
退出，很容易误判成 CPU 不支持某条指令或显卡驱动问题。

实际排查结果是：

1. 使用全新的 `CODEX_HOME` 时程序稳定；复用现有 `~/.codex` 时稳定复现。
2. 只更换 Chromium 的 `--user-data-dir` 没用；Codex 状态与 Chromium 状态是两套东西。
3. 现有状态引用了一个已经不存在的项目根目录。
4. 崩溃前最后一条关键日志是 `Starting git repo watcher`。
5. core dump 指向 Electron/Node worker 的失败处理路径。这里的 `SIGILL` 是致命 worker
   错误后主动触发的 trap，不代表 CPU 缺少指令集。
6. 强制使用预览版已有的仓库监视恢复路径后，应用能够保持运行，Git 变化改由后备刷新处理。

旧包用精确的 `substituteInPlace --replace-fail` 匹配保护 ASAR 修改；一旦上游结构变化，
构建会直接失败，而不会静默修改错误代码。这个兼容处理现在只作为历史记录保留，不会再更新。

## 其他经验和限制

- Nix 构建成功不等于 Electron 图形界面能持续运行，仍然需要真实运行测试。
- 只换 Chromium 用户目录并不能隔离 `~/.codex`；排查已有 Codex 状态时要另设
  `CODEX_HOME`。
- 本仓库从未包含桌面应用源码，只有为上游二进制编写的 Nix 打包表达式。
- 归档包只支持 `x86_64-linux`，从只读 Nix store 刷新插件缓存时还可能出现非致命警告。
- 登录资格、服务端功能和服务可用性仍由 OpenAI 控制。

## 自动更新已经停止

定时 GitHub Actions 工作流、ETag 状态文件和更新脚本已于 2026-08-13 移除。本仓库不再
检查 OpenAI 的滚动 Linux 构件，也不会再自动创建更新 PR。保留的 CI 只检查直接提交到
这个归档仓库的改动。

## 安全与商标

在其他项目报告问题时，不要上传 `auth.json`、令牌或私有项目/会话数据。ChatGPT、Codex
和 OpenAI 是 OpenAI 的商标；本项目与 OpenAI 无隶属或背书关系。

## 许可证

Nix 打包代码采用 [MIT License](LICENSE)。下载的 OpenAI 应用仍受其上游条款约束。
