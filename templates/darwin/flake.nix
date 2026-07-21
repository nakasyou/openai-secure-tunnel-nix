{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    tunnel-client-nix.url = "github:nakasyou/tunnel-client-nix";
    tunnel-client-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      nix-darwin,
      tunnel-client-nix,
      ...
    }:
    {
      darwinConfigurations.example = nix-darwin.lib.darwinSystem {
        modules = [
          tunnel-client-nix.darwinModules.tunnel-client
          ./configuration.nix
        ];
      };
    };
}
