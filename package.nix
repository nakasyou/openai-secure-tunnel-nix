{
  lib,
  buildGoModule,
  fetchFromGitHub,
  runtimeShell,
  stdenv,
}:

buildGoModule rec {
  pname = "tunnel-client";
  version = "0.0.11-dev";

  src = fetchFromGitHub {
    owner = "openai";
    repo = "tunnel-client";
    rev = "43863a6cd1b7e58368de921cfdaac9aadeb671a8";
    hash = "sha256-4ClpOdhPiX135ihuOtYtKNlff7V/ZCZF3x2OkZNKOog=";
  };

  vendorHash = "sha256-6T12SRmoXe28XLBPgh3/rppjvi4Xeqi89znXcByHfWY=";
  subPackages = [ "cmd/client" ];
  env.CGO_ENABLED = "0";

  ldflags = [
    "-s"
    "-w"
    "-X github.com/openai/tunnel-client/pkg/version.GitSHA=${src.rev}"
  ];

  postInstall = ''
    mv "$out/bin/client" "$out/bin/tunnel-client"
  ''
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm755 ${./systemd/tunnel-client-systemd} "$out/bin/tunnel-client-systemd"
    substituteInPlace "$out/bin/tunnel-client-systemd" \
      --replace-fail '#!/usr/bin/env bash' '#!${runtimeShell}'
  '';

  doCheck = true;

  meta = {
    description = "Client for OpenAI Secure MCP Tunnel";
    homepage = "https://github.com/openai/tunnel-client";
    license = lib.licenses.asl20;
    mainProgram = "tunnel-client";
    platforms = lib.platforms.unix;
  };
}
