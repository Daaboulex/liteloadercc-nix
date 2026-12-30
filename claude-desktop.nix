{
  asar,
  claude-desktop,
  jq,
  liteloadercc,
  nodejs,
}:

claude-desktop.overrideAttrs (old: {
  pname = "${old.pname}-liteloadercc";

  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ nodejs ];

  postInstall = (old.postInstall or "") + ''
    node ${./add-loader.mjs} $out/lib/claude-desktop/resources/app.asar ${liteloadercc}/share/liteloadercc/loader
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = (old.nativeInstallCheckInputs or [ ]) ++ [
    asar
    jq
  ];
  installCheckPhase = ''
    runHook preInstallCheck
    mkdir "$TMPDIR/with-loader" "$TMPDIR/original"
    (
      cd "$TMPDIR/with-loader"
      for file in package.json loader/plugin-loader.cjs loader/plugin-host/main.cjs .vite/build/launcher.js; do
        asar extract-file $out/lib/claude-desktop/resources/app.asar "$file"
      done
      jq --exit-status '.main == "loader/plugin-loader.cjs"' package.json
      cmp plugin-loader.cjs ${liteloadercc}/share/liteloadercc/loader/plugin-loader.cjs
      cmp main.cjs ${liteloadercc}/share/liteloadercc/loader/plugin-host/main.cjs
    )
    (
      cd "$TMPDIR/original"
      asar extract-file ${claude-desktop}/lib/claude-desktop/resources/app.asar .vite/build/launcher.js
    )
    cmp "$TMPDIR/with-loader/launcher.js" "$TMPDIR/original/launcher.js"
    runHook postInstallCheck
  '';

  passthru = (old.passthru or { }) // {
    inherit liteloadercc;
  };

  meta = old.meta // {
    description = "Claude desktop app that starts through the LiteLoaderCC plugin loader";
  };
})
