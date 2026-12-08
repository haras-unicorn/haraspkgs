{
  ...
}:

{
  perSystem =
    { pkgs, lib, ... }:
    let
      extraArguments = [
        "--hostname"
        "haraspkgs-extra"
      ];

      filesystem = pkgs.harasPackages.mcp-server-filesystem-bwrap.override {
        extraBwrapArgs = extraArguments;
      };

      git = pkgs.harasPackages.git-mcp-server-bwrap.override {
        extraBwrapArgs = extraArguments;
      };
    in
    {
      checks = {
        flake-root-package = pkgs.runCommand "haraspkgs-flake-root-check" { } ''
          project="$PWD/project"
          mkdir -p "$project/sub/dir"
          touch "$project/flake.nix"

          actual="$(cd "$project/sub/dir" && ${lib.getExe pkgs.harasPackages.flake-root})"
          expected="$(cd "$project" && pwd -P)"

          if [[ "$actual" != "$expected" ]]; then
            echo "flake-root printed '$actual', expected '$expected'" >&2
            exit 1
          fi

          echo "$actual" > "$out"
        '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        # The extra arguments must come after the hardcoded ones, so they win.
        mcp-bwrap-extra-args = pkgs.runCommand "haraspkgs-mcp-bwrap-extra-args" { } ''
          grep -q -- '--setenv HOME "$FS_BASE_DIR" --hostname haraspkgs-extra' \
            ${lib.getExe filesystem}
          grep -q -- '--setenv HOME "$GIT_BASE_DIR" --hostname haraspkgs-extra' \
            ${lib.getExe git}
          touch "$out"
        '';
      };
    };
}
