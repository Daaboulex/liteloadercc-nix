{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

let
  source = (lib.importJSON ./sources.json).liteloadercc;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "liteloadercc";
  inherit (source) version;

  src = fetchFromGitHub {
    inherit (source) owner repo hash;
    tag = "v${finalAttrs.version}";
    sparseCheckout = [
      "/loader/"
      "/builtin-plugins/liteloader-home/"
    ];
    nonConeMode = true;
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/liteloadercc/plugins
    cp -r loader $out/share/liteloadercc/loader
    cp -r builtin-plugins/liteloader-home $out/share/liteloadercc/plugins/liteloader-home
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    grep -F "const HOST_VERSION = '${finalAttrs.version}';" $out/share/liteloadercc/loader/plugin-host/main.cjs
    grep -F '"id": "${finalAttrs.passthru.pluginId}"' $out/share/liteloadercc/plugins/liteloader-home/plugin.json
    runHook postInstallCheck
  '';

  passthru.pluginId = "liteloader-home";

  meta = {
    description = "Plugin loader for the Claude desktop app, with the page that manages its plugins";
    homepage = "https://github.com/${source.owner}/${source.repo}";
    license = {
      fullName = "GNU Affero General Public License v3.0 with the LiteLoaderCC No-Claude Addendum";
      url = "https://github.com/${source.owner}/${source.repo}/blob/v${finalAttrs.version}/LICENSE";
      free = false;
      redistributable = false;
    };
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
