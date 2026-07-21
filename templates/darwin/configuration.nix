{ ... }:

{
  nixpkgs.hostPlatform = "aarch64-darwin";
  system.stateVersion = 6;

  services.openai-tunnel-client.instances.main = {
    enable = true;
    apiKeyFile = "/var/run/secrets/openai-tunnel-api-key";
    settings = {
      config_version = 1;
      control_plane.tunnel_id = "tunnel_replace_me";
      health.listen_addr = "127.0.0.1:8080";
      admin_ui.open_browser = false;
      mcp.server_urls = [
        {
          channel = "main";
          url = "http://127.0.0.1:3000/mcp";
        }
      ];
    };
  };
}
