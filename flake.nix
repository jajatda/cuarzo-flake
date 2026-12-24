{
  description = "NixOS flake for the Cuarzo Framework and Desktop Environment (uses prebuilt binaries on x86_64-linux)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    cuarzo-src = {
      url = "git+https://github.com/CuarzoSoftware/Cuarzo?submodules=1";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, cuarzo-src }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;

      mkCuarzo = pkgs:
        if pkgs.stdenv.hostPlatform.system == "x86_64-linux" then
          pkgs.callPackage ./package-prebuilt.nix { }
        else
          pkgs.callPackage ./package.nix { src = cuarzo-src; };
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          cuarzo = mkCuarzo pkgs;
          cuarzo-from-source = pkgs.callPackage ./package.nix {
            src = cuarzo-src;
          };
        in
        {
          inherit cuarzo cuarzo-from-source;
          default = cuarzo;

          # Core DE without optional productivity/DAW apps
          cuarzo-core-de = cuarzo.override {
            withLevelsPro = false;
            withAudioBox = false;
            withRetina = false;
            withCalendar = false;
            withContacts = false;
            withReminders = false;
            withMail = false;
          };
        });

      overlays.default = final: prev: {
        cuarzo = mkCuarzo final;
      };

      nixosModules = {
        cuarzo = import ./nixos-module.nix self;
        default = self.nixosModules.cuarzo;
      };

      devShells = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            inputsFrom = [ self.packages.${system}.cuarzo-from-source ];
          };
        });
    };
}
