{ pkgs, module }:

let
  evaluated = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    system = pkgs.stdenv.hostPlatform.system;
    modules = [
      module
      ({ pkgs, ... }: {
        services.openai-tunnel-client.instances.test = {
          enable = true;
          package = pkgs.writeShellScriptBin "tunnel-client" "exit 0";
          apiKeyFile = "/run/keys/tunnel-client";
          settings = {
            config_version = 1;
            control_plane.tunnel_id = "tunnel_test";
            mcp.server_urls = [
              {
                channel = "main";
                url = "http://127.0.0.1:3000/mcp";
              }
            ];
          };
        };
      })
    ];
  };
  service = evaluated.config.systemd.services.tunnel-client-test;
in
assert service.serviceConfig.User == "tunnel-client";
assert service.environment.CONTROL_PLANE_API_KEY == "file:%d/control-plane-api-key";
assert service.serviceConfig.LoadCredential == [ "control-plane-api-key:/run/keys/tunnel-client" ];
pkgs.runCommand "tunnel-client-module-evaluation" { } ''
  touch "$out"
''
