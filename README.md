# [UNMAINTAINED] ChatGPT / Codex Desktop for Linux — Nix and NixOS

[中文说明](README.zh-CN.md) · English

![Status: unmaintained](https://img.shields.io/badge/status-unmaintained-red)
![Linux x86_64](https://img.shields.io/badge/Linux-x86__64-blue)
![Nix flake](https://img.shields.io/badge/Nix-flake-5277C3?logo=nixos)

> [!WARNING]
> This personal-use package is no longer maintained. I now use
> [ilysenko/codex-desktop-linux](https://github.com/ilysenko/codex-desktop-linux),
> which supports NixOS and Home Manager directly. This repository's scheduled
> updater has been removed. No new upstream versions, fixes, or support are
> promised, and the archived package may stop building as OpenAI changes its
> rolling Linux artifact.

This repository remains available as an archive of my original Nix packaging
for OpenAI's ChatGPT/Codex Linux desktop preview. It is not an official OpenAI
repository and is not the source code of the desktop application.

## Recommended replacement

Run the maintained community package on NixOS or another Linux system with Nix:

```bash
nix run github:ilysenko/codex-desktop-linux
```

For Home Manager, add the replacement flake and import its native module:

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

The replacement command is `codex-desktop`. Follow its
[Nix documentation](https://github.com/ilysenko/codex-desktop-linux/blob/main/docs/nix.md)
for NixOS modules, optional features, ARM64 support, and current update details.
Do not run the archived `chatgpt` package and `codex-desktop` at the same time;
both use the upstream `Codex` user profile.

## Archived package details

- Last packaged upstream preview: `26.803.81509`
- Architecture: `x86_64-linux` / AMD64
- Upstream artifact: OpenAI's rolling `chatgpt_amd64.deb`
- Fixed Nix hash: `sha256-qb+Ro2j598Tuo4CCqfuPtGuNAFtxmm13FdLloZgsOOs=`
- Archived executable name: `chatgpt`
- License: unfree upstream binary; MIT-licensed Nix packaging

The flake downloaded the official OpenAI binary rather than redistributing it,
patched ELF interpreters, supplied the Electron runtime libraries required on
NixOS, installed desktop integration, and applied one narrowly scoped startup
compatibility patch. Because the upstream URL is a rolling `latest` endpoint,
the archived fixed-output build can fail after the remote file changes.

## Startup crash investigation

The original preview appeared to start normally: Electron reached
`ready-to-show`, the bundled Codex app server initialized, and the window became
visible. About 4–8 seconds later, the main process exited with status `132`
(`SIGILL`). That initially looked like an unsupported CPU instruction or a
graphics-driver failure.

The investigation found:

1. A clean `CODEX_HOME` remained stable, while existing `~/.codex` state
   reproduced the crash.
2. Changing only Chromium's `--user-data-dir` did not help; Codex state and
   Chromium state are separate.
3. The existing state referenced a saved project root that no longer existed.
4. The final relevant log message was `Starting git repo watcher`.
5. Core-dump frames pointed to Electron/Node worker failure handling. The
   `SIGILL` was a deliberate runtime trap after a fatal worker error, not proof
   of a missing CPU instruction set.
6. Forcing the preview's existing repository-watcher recovery path kept the app
   running, with Git changes handled by fallback refreshes.

The old package guarded that ASAR change with an exact
`substituteInPlace --replace-fail` match so an upstream bundle change failed the
build instead of silently patching unrelated code. This workaround is retained
only for historical reference; it will not be updated here.

## Other lessons and limitations

- A successful Nix build does not prove that an Electron GUI remains running;
  a runtime smoke test is still necessary.
- Testing with a clean Chromium profile does not isolate `~/.codex`; use a
  separate `CODEX_HOME` when diagnosing saved Codex state.
- The app source was never included here. This repository contains only the Nix
  packaging expression for an upstream binary.
- The archived package supports only `x86_64-linux` and may emit non-fatal
  read-only plugin-cache warnings from the Nix store.
- Authentication eligibility, server-side features, and service availability
  remain controlled by OpenAI.

## Update automation has stopped

The scheduled GitHub Actions workflow, ETag state, and updater script were
removed on 2026-08-13. This repository no longer checks OpenAI's rolling Linux
artifact and will not create automatic update pull requests. The remaining CI
only checks changes submitted directly to this archived repository.

## Security and trademarks

Do not publish `auth.json`, tokens, or private project/session data when
reporting problems elsewhere. ChatGPT, Codex, and OpenAI are trademarks of
OpenAI. This project is not affiliated with or endorsed by OpenAI.

## License

The Nix packaging code is available under the [MIT License](LICENSE). The
downloaded OpenAI application remains subject to its upstream terms.
