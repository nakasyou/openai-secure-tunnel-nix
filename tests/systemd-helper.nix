{ pkgs }:

pkgs.runCommand "tunnel-client-systemd-helper-test"
  {
    nativeBuildInputs = [ pkgs.tunnel-client ];
  }
  ''
    tunnel-client-systemd generate main \
      --config /etc/tunnel-client/main.yaml \
      --api-key-file /run/secrets/openai-tunnel-api-key \
      --user tunnel-client \
      --group tunnel-client \
      > unit

    grep -F 'ExecStart=${pkgs.tunnel-client}/bin/tunnel-client run --config /etc/tunnel-client/main.yaml' unit
    grep -F 'LoadCredential=control-plane-api-key:/run/secrets/openai-tunnel-api-key' unit
    grep -F 'Environment="CONTROL_PLANE_API_KEY=file:%d/control-plane-api-key"' unit
    grep -F 'Restart=on-failure' unit
    grep -F 'WantedBy=multi-user.target' unit
    touch "$out"
  ''
