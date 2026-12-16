{
  description = "cheddar: set up a new Mac with Homebrew";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];
      shell =
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            # tart: Fair Source licence, free to use for the test VM
            config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "tart";
          };
        in
        pkgs.mkShellNoCC {
          packages =
            with pkgs;
            [
              shellcheck
              shfmt
              nixfmt
            ]
            # the macOS test VM runs only on a Mac
            ++ lib.optionals stdenv.hostPlatform.isDarwin [
              tart
              sshpass
            ];
        };
    in
    {
      devShells = nixpkgs.lib.genAttrs systems (system: {
        default = shell system;
      });
    };
}
