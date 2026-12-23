{
  lib,
  buildNpmPackage,
  nodejs,
}:
buildNpmPackage {
  pname = "clash2sfa";
  version = "0.1.0";

  src = ./.;

  npmDepsHash = "sha256-4KkGkZ00l5QU68TBI/cfra5z6cS25bxrsB6bJhtb4cU=";
  dontNpmBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/clash2sfa" "$out/bin"
    cp package.json convert.mjs server.mjs "$out/lib/clash2sfa/"
    cp -r node_modules "$out/lib/clash2sfa/"

    cat > "$out/bin/clash2sfa" <<EOF
    #!/bin/sh
    exec ${nodejs}/bin/node "$out/lib/clash2sfa/server.mjs" "\$@"
    EOF
    chmod +x "$out/bin/clash2sfa"

    runHook postInstall
  '';

  meta = {
    description = "Clash YAML to sing-box (1.14+) JSON subscription converter";
    mainProgram = "clash2sfa";
    platforms = lib.platforms.linux;
  };
}
