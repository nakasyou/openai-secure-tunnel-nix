{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    types
    ;
  cfg = config.services.openai-tunnel-client;
  yaml = pkgs.formats.yaml { };
  defaultPackage = pkgs.callPackage ../../package.nix { };

  instanceModule = { name, ... }: {
    options = {
      enable = mkEnableOption "OpenAI tunnel-client instance ${name}";
      package = mkOption {
        type = types.package;
        default = cfg.package;
        defaultText = lib.literalExpression "config.services.openai-tunnel-client.package";
        description = "tunnel-client package used for this instance.";
      };
      settings = mkOption {
        type = yaml.type;
        default = { };
        description = "Configuration written as YAML. Do not place secrets here; use credential file options.";
      };
      apiKeyFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        description = "Path to the control-plane API key loaded with systemd credentials.";
      };
      user = mkOption {
        type = types.str;
        default = "tunnel-client";
        description = "User under which the instance runs.";
      };
      group = mkOption {
        type = types.str;
        default = "tunnel-client";
        description = "Group under which the instance runs.";
      };
      environment = mkOption {
        type = types.attrsOf types.str;
        default = { };
        description = "Non-secret environment variables for the service.";
      };
      serviceConfig = mkOption {
        type = types.attrsOf types.anything;
        default = { };
        description = "Extra systemd service settings.";
      };
    };
  };

  enabledInstances = lib.filterAttrs (_: instance: instance.enable) cfg.instances;

  configFor =
    name: instance:
    yaml.generate "tunnel-client-${name}.yaml" (
      lib.recursiveUpdate instance.settings (
        lib.optionalAttrs (instance.apiKeyFile != null) {
          control_plane.api_key = "env:CONTROL_PLANE_API_KEY";
        }
      )
    );

  serviceFor = name: instance: {
    description = "OpenAI tunnel-client instance ${name}";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    environment =
      instance.environment
      // lib.optionalAttrs (instance.apiKeyFile != null) {
        CONTROL_PLANE_API_KEY = "file:%d/control-plane-api-key";
      };
    serviceConfig = {
      Type = "simple";
      User = instance.user;
      Group = instance.group;
      ExecStart = "${lib.getExe instance.package} run --config ${configFor name instance}";
      Restart = "on-failure";
      RestartSec = "2s";
      LoadCredential = lib.optional (
        instance.apiKeyFile != null
      ) "control-plane-api-key:${toString instance.apiKeyFile}";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    }
    // instance.serviceConfig;
  };
in
{
  options.services.openai-tunnel-client = {
    package = mkOption {
      type = types.package;
      default = defaultPackage;
      defaultText = lib.literalExpression "pkgs.callPackage <tunnel-client-nix/package.nix> { }";
      description = "Default tunnel-client package for all instances.";
    };
    instances = mkOption {
      type = types.attrsOf (types.submodule instanceModule);
      default = { };
      description = "Named tunnel-client daemon instances.";
    };
  };

  config = mkIf (enabledInstances != { }) (mkMerge [
    {
      assertions = lib.mapAttrsToList (name: instance: {
        assertion = builtins.match "^[A-Za-z0-9_-]+$" name != null;
        message = "services.openai-tunnel-client instance name '${name}' contains unsupported characters";
      }) enabledInstances;

      users.groups.tunnel-client = { };
      users.users.tunnel-client = {
        isSystemUser = true;
        group = "tunnel-client";
      };
    }
    {
      systemd.services = lib.mapAttrs' (
        name: instance: lib.nameValuePair "tunnel-client-${name}" (serviceFor name instance)
      ) enabledInstances;
    }
  ]);
}
