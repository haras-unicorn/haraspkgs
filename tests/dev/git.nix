{
  self.devTests.git = {
    flake = true;
    value = {
      modules = [
        {
          git = {
            enable = true;
            ignore.patterns = "*.log";
            ignore.templates = [ "Nix" ];
            attributes = "*.nix text";
          };
        }
      ];
      commands = [
        "grep -qx '\\*.log' .gitignore"
        "grep -q '# github/gitignore: Nix.gitignore' .gitignore"
        "grep -qx '\\*.nix text' .gitattributes"
        "git --version"
        "! dev --help | grep -q 'hook-'"
      ];
    };
  };

  self.devTests.git-global-files = {
    flake = true;
    value = {
      modules = [
        (
          { pkgs, lib, ... }:
          {
            bwrap.files."global-config.txt".text = "global\n";
            git = {
              enable = true;
              hooks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
                pre-commit.commands = "true";
              };
            };
            packages = lib.optional pkgs.stdenv.hostPlatform.isLinux (
              pkgs.harasPackages.makeBubblewrapWrapper {
                name = "read-global";
                package = pkgs.writeShellScriptBin "read-global" "cat global-config.txt";
              }
            );
          }
        )
      ];
      commands = [
        ''if [ "$(uname)" = Linux ]; then read-global | grep -qx global; fi''
        "git init --quiet"
        # NOTE: a leading `!` never fails the build under `set -e`
        "if git status --porcelain --untracked-files=all | grep -q global-config; then exit 1; fi"
      ];
    };
  };

  self.devTests.git-hooks = {
    flake = true;
    value = {
      modules = [
        ({ pkgs, lib, ... }: {
          git = {
            enable = true;
            hooks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
              pre-commit.commands = "printf hook > hook.txt";
            };
          };
        })
      ];
      commands = [
        ''if [ "$(uname)" = Linux ]; then dev hook-pre-commit; test "$(cat hook.txt)" = hook; grep -q GIT_CONFIG_KEY_0 "$(command -v git)"; fi''
      ];
    };
  };
}
