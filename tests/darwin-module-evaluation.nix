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
  generatedConfig = builtins.elemAt service.ProgramArguments 3;
in
assert service.UserName == "test-user";
assert service.GroupName == "staff";
assert !(service.EnvironmentVariables ? CONTROL_PLANE_API_KEY);
assert service.RunAtLoad;
assert service.KeepAlive.SuccessfulExit == false;
pkgs.runCommand "tunnel-client-darwin-module-evaluation" { } ''
  grep -F 'api_key: file:/run/keys/tunnel-client' ${generatedConfig}
  touch "$out"
''
