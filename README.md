# liteloadercc-nix

[LiteLoaderCC](https://github.com/LiteLoaderCC/LiteloaderCC) packaged for NixOS. LiteLoaderCC is a
plugin loader for the Claude desktop app: the app starts through it, and plugins then run inside
the app. This flake holds the loader, two of its plugins, a Claude desktop app with the loader in
it and a Home Manager module that sets all of it up.

It is for someone who runs the Claude desktop app of
[llm-agents.nix](https://github.com/numtide/llm-agents.nix) and wants to see what the app sends, or
to open its developer tools.

| Package | What it is |
|---|---|
| `liteloadercc` | The loader and the page that manages its plugins |
| `liteloaderccPlugins.network-inspector` | Records the requests Claude makes and shows them in a window |
| `liteloaderccPlugins.devtools` | Opens the DevTools of the focused Claude window on F12 |
| `claude-desktop-liteloadercc` | The Claude desktop app that starts through the loader |

It builds for `x86_64-linux` and `aarch64-linux`. The checks start the app with the loader in a
headless session and require every plugin to load. No check signs in to an account.

## Before you use it

- A plugin runs inside Claude with the rights of the app. It can read what the app can, your
  conversations included.
- LiteLoaderCC is young, has one maintainer and publishes unsigned releases. This flake therefore
  moves to a new version only after its code was read. [docs/DESIGN.md](docs/DESIGN.md) says how.
- LiteLoaderCC is not made or supported by Anthropic. Its license withholds itself from Anthropic.
- The plugin that changes what Claude reports to its service is not packaged here.

## Install

Add the flake beside llm-agents.nix:

```nix
{
  inputs.liteloadercc = {
    url = "github:Daaboulex/liteloadercc-nix";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.llm-agents.follows = "llm-agents";
  };
}
```

Add both overlays to your package set, `inputs.llm-agents.overlays.shared-nixpkgs` and
`inputs.liteloadercc.overlays.default`, and import `inputs.liteloadercc.homeModules.default` into
Home Manager. Then turn it on:

```nix
{ pkgs, ... }:
{
  programs.liteloadercc = {
    enable = true;
    plugins = [
      pkgs.liteloaderccPlugins.network-inspector
      pkgs.liteloaderccPlugins.devtools
    ];
  };
}
```

The module installs the Claude desktop app itself. Take the plain app out of your packages, because
both provide `bin/claude-desktop`.

## Use

Start Claude as before. LiteLoaderCC adds its page to Claude's settings: it lists the loader, the
plugins and their state, and has a switch for each plugin. A switch takes effect at the next start.

[docs/OPTIONS.md](docs/OPTIONS.md) lists every option of the module.

## Known limits

- The update button on LiteLoaderCC's page cannot write. The plugins are links into the Nix store,
  so a new version comes through this flake.
- The module takes the app itself, `pkgs.llm-agents.claude-desktop.unwrapped`, not the FHS
  environment around it, in which `sudo` does not work. Claude downloads Claude Code and `uv` as
  ordinary Linux programs, so on NixOS turn on `programs.nix-ld.enable`; the module warns without
  it. The virtual machine of Cowork looks for its firmware and `virtiofsd` under `/usr`, where
  only that environment puts them.
- LiteLoaderCC's first start would add privacy switches to the `settings.json` of Claude Code. The
  module prevents that unless you set `claudeCodePrivacyDefaults`.
- The loader writes a log that holds the app's command line to `liteloadercc-loader.log` in the
  temporary directory.

## When it breaks

- The build stops with "the app starts from": Claude changed the file it starts from, and the
  loader no longer fits. Use the plain app until LiteLoaderCC follows.
- Claude runs but no window opens: the loader failed before it handed over to the app. Read
  `liteloadercc-loader.log` in the temporary directory.
- A plugin does not show up: read `plugin-host.log` in `~/.config/LiteLoaderCC/plugins`.
- To go back, set `programs.liteloadercc.enable = false` and install the plain app again.
  `~/.config/LiteLoaderCC` holds LiteLoaderCC's own state and can then be deleted.

## More

- [docs/DESIGN.md](docs/DESIGN.md): how the loader gets into the app, and how a new version is
  held back until it was read
- [docs/OPTIONS.md](docs/OPTIONS.md): the options of the module
- [CONTRIBUTING.md](CONTRIBUTING.md): how to work in this repository

## License

The packaging is [MIT](./LICENSE) licensed. LiteLoaderCC is under the
[AGPL-3.0 with its No-Claude Addendum](https://github.com/LiteLoaderCC/LiteloaderCC/blob/main/LICENSE).
The two plugins are AGPL-3.0 at the versions pinned here.
