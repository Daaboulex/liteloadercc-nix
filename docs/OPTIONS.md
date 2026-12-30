# Options

Every option the modules of this flake declare. This file is generated from the module sources: change a description there, then run `nix run .#std-write-option-reference`.

## Home Manager module

Declared in [module.nix](../module.nix).

### `programs.liteloadercc.enable`

Whether to enable LiteLoaderCC, a plugin loader that the Claude desktop app starts through.

Type: `boolean`. Default: `false`.

### `programs.liteloadercc.package`

The loader, together with the page that manages its plugins.

Type: `package`. Default: `pkgs.liteloadercc`.

### `programs.liteloadercc.claudeCodePrivacyDefaults`

Whether the first start may add its privacy switches to the `settings.json` of Claude Code:
`CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, `DISABLE_TELEMETRY`, `DO_NOT_TRACK`,
`DISABLE_ERROR_REPORTING`, `CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY` and
`DISABLE_FEEDBACK_COMMAND`. Claude Code's documentation says the first two can make
Remote Control unavailable, and the file is often kept by something else.

Off writes LiteLoaderCC's own state file once, when there is none, with the mark that
this step is done. The switches stay available on its page in Claude's settings.

Type: `boolean`. Default: `false`.

### `programs.liteloadercc.claudeDesktop`

The Claude desktop app the loader is put into: the app itself, as it installs to
`lib/claude-desktop`, not an FHS environment around it.

Type: `package`. Default: `pkgs.llm-agents.claude-desktop.unwrapped`.

### `programs.liteloadercc.finalPackage`

The Claude desktop app with the loader in it, which this module installs.

Type: `package`. Read only.

### `programs.liteloadercc.plugins`

Plugins to link into the plugin directory, `$XDG_CONFIG_HOME/LiteLoaderCC/plugins`.
A plugin runs inside Claude with the rights of the app, so it can read what the app can.

Type: `list of package`. Default: `[ ]`. Example: `[ pkgs.liteloaderccPlugins.network-inspector ]`.
