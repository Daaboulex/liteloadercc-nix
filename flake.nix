{
  description = "LiteLoaderCC, a plugin loader for the Claude desktop app, with its plugins and a Home Manager module";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    std = {
      url = "github:Daaboulex/nix-packaging-standard/release";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.git-hooks.follows = "git-hooks";
    };
  };

  outputs =
    inputs@{ flake-parts, self, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      imports = [
        inputs.std.flakeModules.base
        {
          perSystem.std.option-reference = {
            "Home Manager module" = ./module.nix;
          };
        }
      ];

      flake.overlays.default = final: _prev: {
        liteloadercc = final.callPackage ./package.nix { };
        liteloaderccPlugins = final.callPackages ./plugins.nix { };
        claude-desktop-liteloadercc = final.callPackage ./claude-desktop.nix {
          claude-desktop = final.llm-agents.claude-desktop.unwrapped;
        };
      };
      flake.homeModules.default = import ./module.nix;

      perSystem =
        { system, lib, ... }:
        let
          overlays = [
            inputs.llm-agents.overlays.shared-nixpkgs
            self.overlays.default
          ];
          pkgs = import inputs.nixpkgs {
            inherit system overlays;
            config.allowUnfree = true;
          };
          plugins = [
            pkgs.liteloadercc
            pkgs.liteloaderccPlugins.network-inspector
            pkgs.liteloaderccPlugins.devtools
          ];
          firstStart =
            { name, stepAlreadyDone }:
            inputs.std.lib.inBareSession {
              inherit pkgs name;
              nativeBuildInputs = [
                pkgs.claude-desktop-liteloadercc
                pkgs.jq
              ];
              script = ''
                set -eu
                home=$HOME/.config/LiteLoaderCC/plugins
                mkdir -p "$home"
                ${lib.concatMapStrings (plugin: ''
                  ln -s ${plugin}/share/liteloadercc/plugins/${plugin.pluginId} "$home/${plugin.pluginId}"
                '') plugins}
                ${lib.optionalString stepAlreadyDone ''
                  install -m 644 ${./state-seed.json} "$home/plugin-host.json"
                ''}
                export LITELOADERCC_LOG=$TMPDIR/loader.log
                claude-desktop >"$TMPDIR/claude.log" 2>&1 &
                claude=$!
                fail() {
                  echo "$1"
                  tail -n 40 "$TMPDIR/claude.log" "$LITELOADERCC_LOG" "$home/plugin-host.log" || true
                  exit 1
                }
                wait_for() {
                  for _ in $(seq "$3"); do
                    if grep -qF "$1" "$2" 2>/dev/null; then return; fi
                    kill -0 "$claude" || fail "Claude ended before: $4"
                    sleep 1
                  done
                  fail "after $3 seconds still not: $4"
                }
                wait_for "handing off to original entry" "$LITELOADERCC_LOG" 180 "the loader handed over to Claude"
                wait_for "loaded ${toString (lib.length plugins)}/${toString (lib.length plugins)} plugin(s)" "$home/plugin-host.log" 60 "every plugin loaded"
                sleep 20
                kill -0 "$claude" || fail "Claude ended after the loader handed over to it"
                ${
                  if stepAlreadyDone then
                    ''
                      [ ! -e "$HOME/.claude/settings.json" ] || fail "Claude Code's settings.json was written although the step was marked done"
                    ''
                  else
                    ''
                      jq --exit-status '.env.DISABLE_TELEMETRY == "1"' "$HOME/.claude/settings.json" \
                        || fail "the first start did not add its switches, so the other check proves nothing"
                    ''
                }
                kill "$claude"
              '';
            };
        in
        {
          packages.default = pkgs.liteloadercc;
          packages.liteloadercc = pkgs.liteloadercc;
          packages.network-inspector = pkgs.liteloaderccPlugins.network-inspector;
          packages.devtools = pkgs.liteloaderccPlugins.devtools;
          packages.claude-desktop-liteloadercc = pkgs.claude-desktop-liteloadercc;

          checks.sources-reviewed =
            let
              unread = lib.filterAttrs (_: source: source.reviewed.hash != source.hash) (
                lib.importJSON ./sources.json
              );
              ask =
                name: source:
                "${name} ${source.version} has not been read. Read every changed file in https://github.com/${source.owner}/${source.repo}/compare/v${source.reviewed.version}...v${source.version}, then set its reviewed version and hash in sources.json to the pinned ones.";
            in
            pkgs.runCommand "sources-reviewed" {
              holds =
                assert lib.assertMsg (unread == { }) (lib.concatStringsSep "\n" (lib.mapAttrsToList ask unread));
                true;
            } "touch $out";

          checks.add-loader = pkgs.runCommand "add-loader-test" { nativeBuildInputs = [ pkgs.nodejs ]; } ''
            node --test ${
              lib.fileset.toSource {
                root = ./.;
                fileset = lib.fileset.unions [
                  ./add-loader.mjs
                  ./tests/add-loader.test.mjs
                ];
              }
            }/tests/add-loader.test.mjs
            touch $out
          '';

          checks.gui-starts-bare = inputs.std.lib.guiStartsBare {
            inherit pkgs;
            app = pkgs.claude-desktop-liteloadercc;
            absent."libva.so.2" = "Chromium decodes video with it, and the app's own package leaves it out";
          };
          checks.first-start-leaves-claude-code-alone = firstStart {
            name = "first-start-leaves-claude-code-alone";
            stepAlreadyDone = true;
          };
          checks.first-start-unmarked-writes-switches = firstStart {
            name = "first-start-unmarked-writes-switches";
            stepAlreadyDone = false;
          };

          checks.module-eval = inputs.std.lib.homeModuleCheck {
            inherit (inputs) nixpkgs home-manager;
            inherit system overlays;
            module = ./module.nix;
            config = import ./tests/every-option.nix;
          };
          checks.module-eval-defaults = inputs.std.lib.homeModuleCheck {
            inherit (inputs) nixpkgs home-manager;
            inherit system overlays;
            module = ./module.nix;
            config.programs.liteloadercc.enable = true;
          };
        };
    };
}
