# tunnel-client-nix

Nix packages and multi-instance NixOS/nix-darwin modules for
[`openai/tunnel-client`](https://github.com/openai/tunnel-client).

> This is an independent packaging project and is not an official OpenAI project.

## Outputs

- `packages.<system>.tunnel-client`
- `nixosModules.tunnel-client` (also `nixosModules.default`)
- `darwinModules.tunnel-client` (also `darwinModules.default`)
- `overlays.default`
- `templates.default`
- `templates.darwin`

The package contains the Secure MCP Tunnel client. It connects directly to the
OpenAI-hosted tunnel service over outbound HTTPS; no additional tunnel daemon is
packaged or configured.

## NixOS

Add `nixosModules.tunnel-client`, then configure one or more named instances:

```nix
services.openai-tunnel-client.instances.internal-tools = {
  enable = true;
  apiKeyFile = config.sops.secrets.openai-tunnel-api-key.path;

  settings = {
    config_version = 1;
    control_plane.tunnel_id = "tunnel_0123456789abcdef0123456789abcdef";
    health.listen_addr = "127.0.0.1:8080";
    admin_ui.open_browser = false;
    mcp.server_urls = [{
      channel = "main";
      url = "http://127.0.0.1:3000/mcp";
    }];
  };
};
```

`settings` is emitted as YAML and intentionally follows the upstream schema.
Never put secret values there: generated files live in `/nix/store`. Use
`apiKeyFile`; it is supplied through a systemd credential as a `file:`
reference. The option accepts a path from sops-nix, agenix, or a manually
provisioned file.

Each instance can override `package`, `user`, `group`, `environment`, and
`serviceConfig`. The module creates the default
`tunnel-client` system user and group. Override them when a stdio MCP child must
access user files, sockets, or other local resources.

## macOS with nix-darwin

Import `darwinModules.tunnel-client` and configure the same `instances` API:

```nix
{
  imports = [ inputs.tunnel-client-nix.darwinModules.tunnel-client ];

  services.openai-tunnel-client.instances.main = {
    enable = true;
    apiKeyFile = "/var/run/secrets/openai-tunnel-api-key";

    # Use an existing account when MCP needs user-owned files or sockets.
    user = "your-macos-user";
    group = "staff";

    settings = {
      config_version = 1;
      control_plane.tunnel_id = "tunnel_0123456789abcdef0123456789abcdef";
      health.listen_addr = "127.0.0.1:8080";
      admin_ui.open_browser = false;
      mcp.server_urls = [{
        channel = "main";
        url = "http://127.0.0.1:3000/mcp";
      }];
    };
  };
}
```

This creates the system LaunchDaemon `org.nixos.tunnel-client-main`. It starts
at boot and restarts after an unsuccessful exit. The default `user = null` runs
as root; selecting an existing macOS user is recommended for stdio MCP servers.
The selected user must be able to read `apiKeyFile`.

```console
sudo darwin-rebuild switch --flake .#your-host
sudo launchctl print system/org.nixos.tunnel-client-main
tail -f /var/log/tunnel-client-main.log
```

Initialize a complete Apple Silicon example with:

```console
nix flake init -t github:nakasyou/tunnel-client-nix#darwin
```

The pinned nixpkgs 26.11 supports Apple Silicon macOS. The module remains usable
on Intel macOS when the consuming flake follows the nixpkgs 26.05 Darwin branch,
which still supports `x86_64-darwin`.

## Ubuntu and other systemd Linux distributions

Install the package into a root-owned profile so the service executable remains
available independently of a login session:

```console
sudo nix profile install github:nakasyou/tunnel-client-nix
```

Prepare an upstream-compatible YAML config and API-key file, then install a
named unit. `--create-user` creates the default `tunnel-client` system account:

```console
sudo mkdir -p /etc/tunnel-client /run/secrets
sudo editor /etc/tunnel-client/main.yaml
sudo editor /run/secrets/openai-tunnel-api-key
sudo chmod 600 /run/secrets/openai-tunnel-api-key

sudo /nix/var/nix/profiles/default/bin/tunnel-client-systemd install main \
  --config /etc/tunnel-client/main.yaml \
  --api-key-file /run/secrets/openai-tunnel-api-key \
  --create-user
```

The helper installs `/etc/systemd/system/tunnel-client-main.service`, reloads
systemd, and enables and starts it. It stores only the secret file path in the
unit, not the API key. systemd reads the root-owned source using
`LoadCredential` and exposes a private credential file to the service.

Inspect or remove the service with:

```console
systemctl status tunnel-client-main
journalctl -u tunnel-client-main -f
sudo tunnel-client-systemd uninstall main
```

To review a unit without changing the system:

```console
tunnel-client-systemd generate main \
  --config /etc/tunnel-client/main.yaml \
  --api-key-file /run/secrets/openai-tunnel-api-key
```

Use `--user NAME --group GROUP` instead of `--create-user` when a stdio MCP
server needs access to files or sockets owned by an existing account. Pass
`--no-start` to install and enable the unit without starting it immediately.

## Commands

```console
nix run github:nakasyou/tunnel-client-nix
nix flake check
nix flake init -t github:nakasyou/tunnel-client-nix
```

The client is pinned to commit `43863a6cd1b7e58368de921cfdaac9aadeb671a8`
(the upstream `v0.0.11-dev` tag).
