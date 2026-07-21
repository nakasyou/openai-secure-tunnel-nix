{ pkgs, module }:

pkgs.testers.runNixOSTest {
  name = "tunnel-client-service";

  nodes.machine = { pkgs, ... }: {
    imports = [ module ];

    environment.etc."tunnel-client-api-key" = {
      text = "not-a-real-secret";
      mode = "0400";
    };

    services.openai-tunnel-client.instances.test = {
      enable = true;
      package = pkgs.writeShellScriptBin "tunnel-client" ''
        test "$1" = run
        test "$2" = --config
        test -r "$3"
        test "$(cat "$CREDENTIALS_DIRECTORY/control-plane-api-key")" = not-a-real-secret
        sleep infinity
      '';
      apiKeyFile = "/etc/tunnel-client-api-key";
      settings = {
        config_version = 1;
        control_plane.tunnel_id = "tunnel_test";
      };
    };
  };

  testScript = ''
    machine.wait_for_unit("tunnel-client-test.service")
    machine.succeed("systemctl is-active tunnel-client-test.service")
  '';
}
