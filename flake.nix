{
  description = "Unofficial Nix package for the official OpenAI ChatGPT/Codex Linux preview";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      mkPkgs =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = package: nixpkgs.lib.getName package == "chatgpt";
        };
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = mkPkgs system;
          chatgpt = pkgs.callPackage ./package.nix { };
        in
        {
          inherit chatgpt;
          default = chatgpt;
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.chatgpt}/bin/chatgpt";
        };
      });

      checks = forAllSystems (system: {
        package = self.packages.${system}.chatgpt;
      });

      formatter = forAllSystems (system: (mkPkgs system).nixfmt);

      overlays.default = final: _previous: {
        chatgpt = final.callPackage ./package.nix { };
      };
    };
}
