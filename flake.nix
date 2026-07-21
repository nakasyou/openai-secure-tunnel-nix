{
  description = "Nix packages and modules for openai/tunnel-client";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.nix-darwin = {
    url = "github:nix-darwin/nix-darwin/master";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      nix-darwin,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              overlays = [ self.overlays.default ];
            }
          )
        );
    in
    {
      overlays.default = final: _prev: {
        tunnel-client = final.callPackage ./package.nix { };
      };

      packages = forAllSystems (pkgs: {
        inherit (pkgs) tunnel-client;
        default = pkgs.tunnel-client;
      });

      nixosModules = {
        default = self.nixosModules.tunnel-client;
        tunnel-client = import ./modules/nixos;
      };

      darwinModules = {
        default = self.darwinModules.tunnel-client;
        tunnel-client = import ./modules/darwin;
      };

      templates.default = {
        path = ./templates/nixos;
        description = "NixOS OpenAI tunnel-client configuration";
      };

      templates.darwin = {
        path = ./templates/darwin;
        description = "nix-darwin OpenAI tunnel-client configuration";
      };

      checks = forAllSystems (
        pkgs:
        {
          package = pkgs.tunnel-client;
          systemd-helper = import ./tests/systemd-helper.nix { inherit pkgs; };
          module-evaluation = import ./tests/module-evaluation.nix {
            inherit pkgs;
            module = self.nixosModules.tunnel-client;
          };
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.isLinux {
          nixos-service = import ./tests/nixos-service.nix {
            inherit pkgs;
            module = self.nixosModules.tunnel-client;
          };
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.isDarwin {
          darwin-module = import ./tests/darwin-module-evaluation.nix {
            inherit pkgs nix-darwin;
            module = self.darwinModules.tunnel-client;
          };
        }
      );
    };
}
