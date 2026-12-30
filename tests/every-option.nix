{ pkgs, ... }:
{
  programs.liteloadercc = {
    enable = true;
    package = pkgs.liteloadercc;
    claudeDesktop = pkgs.llm-agents.claude-desktop.unwrapped;
    plugins = [
      pkgs.liteloaderccPlugins.network-inspector
      pkgs.liteloaderccPlugins.devtools
    ];
    claudeCodePrivacyDefaults = true;
  };
}
