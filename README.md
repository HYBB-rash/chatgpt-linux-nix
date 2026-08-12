# ChatGPT / Codex App for Linux — Nix and NixOS package

[中文说明](README.zh-CN.md) · English

[![Nix flake check](https://github.com/HYBB-rash/chatgpt-linux-nix/actions/workflows/ci.yml/badge.svg)](https://github.com/HYBB-rash/chatgpt-linux-nix/actions/workflows/ci.yml)
![Linux x86_64](https://img.shields.io/badge/Linux-x86__64-blue)
![Nix flake](https://img.shields.io/badge/Nix-flake-5277C3?logo=nixos)

Run the official OpenAI ChatGPT/Codex desktop **Linux preview** on NixOS or any Linux distribution with Nix. This flake packages the official `chatgpt_amd64.deb`, supplies its Electron runtime libraries, and applies a compatibility workaround for a startup crash found with existing Codex projects.

**Maintainer:** [HYBB-rash](https://github.com/HYBB-rash)

> [!IMPORTANT]
> This is a personal-use Nix package maintained by HYBB-rash, not an official OpenAI repository. It is shared as-is for others who may find it useful; timely fixes and upstream updates are not guaranteed. The package downloads an official preview artifact from OpenAI's `oaistatic.com` CDN without redistributing it. OpenAI's [public Codex app announcement](https://openai.com/index/introducing-the-codex-app/) currently documents macOS and Windows availability, so treat this Linux build as unsupported preview software.

## Quick start

```bash
nix run github:HYBB-rash/chatgpt-linux-nix
```

The executable is named `chatgpt`. It uses the same `~/.codex` configuration, login, skills, plugins, and project state as Codex CLI and the Codex desktop app.

## Install

### Nix profile

```bash
nix profile install github:HYBB-rash/chatgpt-linux-nix
chatgpt
```

To pin the tested package release:

```bash
nix profile install github:HYBB-rash/chatgpt-linux-nix/v26.803.81509
```

### Home Manager

Add the input to your `flake.nix`:

```nix
inputs.chatgpt-linux-nix = {
  url = "github:HYBB-rash/chatgpt-linux-nix";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Then add the package to your Home Manager module:

```nix
{ inputs, pkgs, ... }:
{
  home.packages = [
    inputs.chatgpt-linux-nix.packages.${pkgs.system}.default
  ];
}
```

Pass `inputs` through `extraSpecialArgs` if your Home Manager configuration does not already do so.

### NixOS with the overlay

```nix
{ inputs, lib, pkgs, ... }:
{
  nixpkgs.overlays = [ inputs.chatgpt-linux-nix.overlays.default ];
  nixpkgs.config.allowUnfreePredicate = package:
    lib.getName package == "chatgpt";

  environment.systemPackages = [ pkgs.chatgpt ];
}
```

## What is packaged

- Upstream preview: `26.803.81509`
- Architecture: `x86_64-linux` / AMD64
- Upstream artifact: [`chatgpt_amd64.deb`](https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_amd64.deb)
- Fixed Nix hash: `sha256-qb+Ro2j598Tuo4CCqfuPtGuNAFtxmm13FdLloZgsOOs=`
- License: unfree upstream binary; MIT-licensed Nix packaging

The upstream URL is a rolling `latest` endpoint. The fixed hash makes this flake reproducible and prevents an unnoticed upstream replacement from changing an existing package build.

## Compatibility work included

The Debian preview is not directly runnable on NixOS. This package:

- patches the ELF interpreter for Electron and bundled helper executables;
- provides GTK, NSS, X11, Wayland-adjacent, Mesa, PipeWire, Qt, and other runtime libraries;
- exposes `/run/opengl-driver/lib` for NixOS graphics drivers;
- supplies desktop integration and the `chatgpt` launcher;
- patches the app's ASAR archive so the Git repository watcher uses its recovery mode instead of terminating the app.

## The startup crash we found

The original preview appeared to launch normally: Electron reached `ready-to-show`, the bundled Codex app server initialized, and the window became visible. About 4–8 seconds later, the main process exited with status `132` (`SIGILL`). That made the problem look like an unsupported CPU instruction or graphics-driver failure.

The actual investigation showed:

1. A clean `CODEX_HOME` remained stable, while the existing `~/.codex` state reproduced the crash.
2. A clean Chromium `--user-data-dir` alone did **not** fix it. Codex state and Chromium state are separate.
3. The existing state contained saved projects, including a project root that no longer existed.
4. The last log line before the crash was `Starting git repo watcher`.
5. Core-dump frames pointed into Electron/Node worker message handling and Node's fatal-report path. The `SIGILL` was a deliberate runtime trap after a fatal worker failure, not evidence that the CPU lacked an instruction set.
6. The preview's Git watcher failed while initializing repository state. Forcing its existing recovery path stopped the crash while retaining project functionality through fallback refreshes.

The workaround is intentionally narrow and guarded by an exact `substituteInPlace --replace-fail` match. A changed upstream bundle will fail the Nix build instead of silently applying the patch to the wrong code.

## Known limitations

- Only `x86_64-linux` is packaged. There is no ARM64 artifact here.
- Git repository updates use the app's recovery/fallback refresh path instead of the native live watcher. Git status may refresh less immediately.
- The desktop app source is not included. This repository contains only the open Nix packaging expression and downloads the upstream binary during the build.
- The preview may log non-fatal read-only permission warnings while refreshing bundled plugin caches from the Nix store. Installed plugins still loaded in testing.
- The package has been tested on NixOS. Other Linux distributions with Nix should work, but proprietary GPU setups may require their usual NixGL integration.
- Upstream preview behavior, authentication eligibility, and service availability can change without notice.

## Troubleshooting

### The app still exits immediately

Confirm that the active command points to this package:

```bash
readlink -f "$(command -v chatgpt)"
```

Run it in a terminal and look for `Git repo watcher using recovery mode`. If another `chatgpt` package appears first in `PATH`, remove or reorder the older package.

### Test with isolated state

This diagnostic does not modify your normal Codex state, but it starts signed out:

```bash
mkdir -p /tmp/chatgpt-clean/codex-home /tmp/chatgpt-clean/user-data
CODEX_HOME=/tmp/chatgpt-clean/codex-home \
  chatgpt --user-data-dir=/tmp/chatgpt-clean/user-data
```

If the isolated launch works but the normal launch does not, open an issue with the terminal output and your distribution details. Do not attach `auth.json`, tokens, or the contents of private project/session files.

### Check the flake locally

```bash
git clone https://github.com/HYBB-rash/chatgpt-linux-nix.git
cd chatgpt-linux-nix
nix flake check
nix run .
```

## Updating the preview

OpenAI's download URL is rolling. An update requires reviewing the new Debian package rather than merely changing the hash:

1. Prefetch the current artifact with `nix store prefetch-file --json URL`.
2. Inspect the Debian metadata and update `version` and `hash` in `package.nix`.
3. Verify every patched helper executable and shared-library dependency.
4. Confirm that the exact ASAR watcher patch still matches and remains necessary.
5. Run `nix flake check`, then launch with both clean and existing Codex state.

Pull requests that include the upstream version, hash, build result, and runtime test notes are welcome.

### Automatic update pull requests

The `Check for upstream ChatGPT Linux preview updates` workflow polls the upstream HTTP `ETag` every 15 minutes on a best-effort GitHub Actions schedule. When the artifact changes, it:

1. downloads the new Debian package and validates its package name and architecture;
2. reads the Debian version and calculates its Nix SHA-256 hash;
3. updates `package.nix` and the documented version metadata;
4. runs `nix flake check --print-build-logs`;
5. creates or refreshes the `automation/update-chatgpt` pull request.

The PR is never merged automatically. A build failure is recorded in the PR and fails the updater run. A successful Nix build still cannot prove that the Electron GUI works, so runtime testing remains a manual merge requirement. GitHub scheduled workflows may run late; the 15-minute interval is a polling target, not a delivery guarantee.

## Security and trademarks

This package does not change OpenAI authentication, sandboxing, network behavior, or telemetry. Review `package.nix` before running untrusted updates. ChatGPT, Codex, and OpenAI are trademarks of OpenAI. This project is not affiliated with or endorsed by OpenAI.

## License

The Nix packaging code is available under the [MIT License](LICENSE). The downloaded OpenAI application remains subject to its upstream terms.
