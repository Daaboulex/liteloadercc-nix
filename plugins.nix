{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  jq,
}:

let
  sources = lib.importJSON ./sources.json;
  plugin =
    {
      pname,
      pluginId,
      source,
      description,
    }:
    stdenvNoCC.mkDerivation {
      inherit pname;
      inherit (source) version;

      src = fetchFromGitHub {
        inherit (source) owner repo hash;
        tag = "v${source.version}";
      };

      dontConfigure = true;
      dontBuild = true;

      installPhase = ''
        runHook preInstall
        mkdir -p $out/share/liteloadercc/plugins/${pluginId}
        cp -r ./* $out/share/liteloadercc/plugins/${pluginId}
        runHook postInstall
      '';

      doInstallCheck = true;
      nativeInstallCheckInputs = [ jq ];
      installCheckPhase = ''
        runHook preInstallCheck
        jq --exit-status --arg id ${pluginId} --arg version ${source.version} \
          '.id == $id and .version == $version' \
          $out/share/liteloadercc/plugins/${pluginId}/plugin.json
        runHook postInstallCheck
      '';

      passthru = { inherit pluginId; };

      meta = {
        inherit description;
        homepage = "https://github.com/${source.owner}/${source.repo}";
        license = lib.licenses.agpl3Only;
        platforms = [
          "x86_64-linux"
          "aarch64-linux"
        ];
      };
    };
in
{
  network-inspector = plugin {
    pname = "liteloadercc-network-inspector";
    pluginId = "network-inspector";
    source = sources.network-inspector;
    description = "LiteLoaderCC plugin that records the requests Claude makes and shows them in a window";
  };

  devtools = plugin {
    pname = "liteloadercc-devtools";
    pluginId = "devtools-plugin";
    source = sources.devtools;
    description = "LiteLoaderCC plugin that opens the DevTools of the focused Claude window on F12";
  };
}
