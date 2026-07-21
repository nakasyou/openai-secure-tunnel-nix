{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    tunnel-client-nix.url = "github:nakasyou/tunnel-client-nix";
    tunnel-client-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { nixpkgs, tunnel-client-nix, ... }: {
    nixosConfigurations.example = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        tunnel-client-nix.nixosModules.tunnel-client
        ./configuration.nix
      ];
    };
  };
}
