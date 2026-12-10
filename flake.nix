{
  description = "U.B. Funkeys (FunkeyOne) under Wine, with USB portal support";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = {
    self,
    nixpkgs,
  }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    version = "1.0.2";
    shims = pkgs.pkgsCross.mingwW64.callPackage ./nix/shims.nix {inherit version;};
    funkeyone = pkgs.callPackage ./nix/package.nix {inherit version shims;};
  in {
    packages.${system}.default = funkeyone;

    nixosModules.default = import ./nix/module.nix self;

    devShells.${system}.default = pkgs.mkShell {
      inputsFrom = [funkeyone];
      packages = [
        pkgs.pkgsCross.mingwW64.stdenv.cc
        pkgs.wineWow64Packages.stable
        pkgs.winetricks
        pkgs.alejandra
        pkgs.shfmt
      ];
    };

    formatter.${system} = pkgs.alejandra;
  };
}
