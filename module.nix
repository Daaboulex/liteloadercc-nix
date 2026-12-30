{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  cfg = config.programs.liteloadercc;
  pluginHome = "LiteLoaderCC/plugins";
  stateFile = "${config.xdg.configHome}/${pluginHome}/plugin-host.json";
in
{
  options.programs.liteloadercc = {
    enable = lib.mkEnableOption "LiteLoaderCC, a plugin loader that the Claude desktop app starts through";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.liteloadercc;
      defaultText = lib.literalExpression "pkgs.liteloadercc";
      description = "The loader, together with the page that manages its plugins.";
    };

    claudeDesktop = lib.mkOption {
      type = lib.types.package;
      default = pkgs.llm-agents.claude-desktop.unwrapped;
      defaultText = lib.literalExpression "pkgs.llm-agents.claude-desktop.unwrapped";
      description = ''
        The Claude desktop app the loader is put into: the app itself, as it installs to
        `lib/claude-desktop`, not an FHS environment around it.
      '';
    };

    plugins = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression "[ pkgs.liteloaderccPlugins.network-inspector ]";
      description = ''
        Plugins to link into the plugin directory, `$XDG_CONFIG_HOME/LiteLoaderCC/plugins`.
        A plugin runs inside Claude with the rights of the app, so it can read what the app can.
      '';
    };

    claudeCodePrivacyDefaults = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether the first start may add its privacy switches to the `settings.json` of Claude Code:
        `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, `DISABLE_TELEMETRY`, `DO_NOT_TRACK`,
        `DISABLE_ERROR_REPORTING`, `CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY` and
        `DISABLE_FEEDBACK_COMMAND`. Claude Code's documentation says the first two can make
        Remote Control unavailable, and the file is often kept by something else.

        Off writes LiteLoaderCC's own state file once, when there is none, with the mark that
        this step is done. The switches stay available on its page in Claude's settings.
      '';
    };

    finalPackage = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "The Claude desktop app with the loader in it, which this module installs.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.liteloadercc.finalPackage = pkgs.claude-desktop-liteloadercc.override {
      claude-desktop = cfg.claudeDesktop;
      liteloadercc = cfg.package;
    };

    home.packages = [ cfg.finalPackage ];

    warnings = lib.optional (osConfig != null && !osConfig.programs.nix-ld.enable) ''
      programs.liteloadercc: Claude downloads Claude Code and uv as ordinary Linux programs, and
      NixOS starts those only with programs.nix-ld.enable = true. Without it Claude Code sessions
      in the app do not start.
    '';

    xdg.configFile = lib.listToAttrs (
      map (plugin: {
        name = "${pluginHome}/${plugin.pluginId}";
        value.source = "${plugin}/share/liteloadercc/plugins/${plugin.pluginId}";
      }) ([ cfg.package ] ++ cfg.plugins)
    );

    home.activation.liteloaderccState = lib.mkIf (!cfg.claudeCodePrivacyDefaults) (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ ! -e ${lib.escapeShellArg stateFile} ]; then
          run install -D -m 644 ${./state-seed.json} ${lib.escapeShellArg stateFile}
        fi
      ''
    );
  };
}
