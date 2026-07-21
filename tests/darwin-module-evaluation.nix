{
  pkgs,
  nix-darwin,
  module,
}:

let
  evaluated = nix-darwin.lib.darwinSystem {
    modules = [
      module
      {
        nixpkgs.hostPlatform = pkgs.stdenv.hostPlatform.system;
        system.stateVersion = 6;
        services.openai-tunnel-client.instances.test = {
          enable = true;
          package = pkgs.writeShellScriptBin "tunnel-client" "exit 0";
          apiKeyFile = "/run/keys/tunnel-client";
          user = "test-user";
          group = "staff";
          settings = {
            config_version = 1;
            control_plane.tunnel_id = "tunnel_test";
          };
        };
      }
    ];
  };
  service = evaluated.config.launchd.daemons.tunnel-client-test.serviceConfig;
in
assert service.UserName == "test-user";
assert service.GroupName == "staff";
assert service.EnvironmentVariables.CONTROL_PLANE_API_KEY == "file:/run/keys/tunnel-client";
assert service.RunAtLoad;
assert service.KeepAlive.SuccessfulExit == false;
pkgs.runCommand "tunnel-client-darwin-module-evaluation" { } ''
  touch "$out"
''
