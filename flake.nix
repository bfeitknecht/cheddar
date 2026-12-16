{
  description = "cheddar: set up a new Mac with Homebrew";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      system = "aarch64-darwin";
      pkgs = import nixpkgs {
        inherit system;
        # tart: Fair Source licence, free to use for this test VM
        config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "tart";
      };
    in
    {
      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          shellcheck
          shfmt
          nixfmt
          tart
          sshpass
        ];
      };
    };
}
