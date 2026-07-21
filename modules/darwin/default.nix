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
        description = "Configuration written as YAML. Do not place secrets here; use apiKeyFile.";
      };
      apiKeyFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        description = "Path to the control-plane API key. Only its file reference is passed to the process.";
      };
      user = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Existing macOS user for the LaunchDaemon. Null runs it as root.";
      };
      group = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Existing macOS group for the LaunchDaemon.";
      };
      environment = mkOption {
        type = types.attrsOf types.str;
        default = { };
        description = "Non-secret environment variables for the daemon.";
      };
      serviceConfig = mkOption {
        type = types.attrsOf types.anything;
        default = { };
        description = "Extra launchd service settings.";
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

  daemonFor = name: instance: {
    serviceConfig = {
      ProgramArguments = [
        (lib.getExe instance.package)
        "run"
        "--config"
        (configFor name instance)
      ];
      RunAtLoad = true;
      KeepAlive = {
        SuccessfulExit = false;
      };
      ProcessType = "Background";
      ThrottleInterval = 2;
      EnvironmentVariables =
        instance.environment
        // lib.optionalAttrs (instance.apiKeyFile != null) {
          CONTROL_PLANE_API_KEY = "file:${toString instance.apiKeyFile}";
        };
      StandardOutPath = "/var/log/tunnel-client-${name}.log";
      StandardErrorPath = "/var/log/tunnel-client-${name}.error.log";
    }
    // lib.optionalAttrs (instance.user != null) { UserName = instance.user; }
    // lib.optionalAttrs (instance.group != null) { GroupName = instance.group; }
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
      description = "Named tunnel-client LaunchDaemon instances.";
    };
  };

  config = mkIf (enabledInstances != { }) {
    assertions = lib.mapAttrsToList (name: instance: {
      assertion = builtins.match "^[A-Za-z0-9_-]+$" name != null;
      message = "services.openai-tunnel-client instance name '${name}' contains unsupported characters";
    }) enabledInstances;

    launchd.daemons = lib.mapAttrs' (
      name: instance: lib.nameValuePair "tunnel-client-${name}" (daemonFor name instance)
    ) enabledInstances;
  };
}
