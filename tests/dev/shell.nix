{
  self.devTests.shell = {
    flake = true;
    value = {
      modules = [
        ({ pkgs, ... }: {
          packages = [ pkgs.hello ];
          env.EXAMPLE = "shell-value";
          shellHook = "echo example > shell-hook.txt";
        })
      ];
      commands = [
        ''test "$EXAMPLE" = shell-value''
        "grep -qx example shell-hook.txt"
        "hello --greeting shell-package"
      ];
    };
  };

  self.devTests.shell-bash-interactive = {
    flake = true;
    value = {
      modules = [
        ({ pkgs, ... }: {
          env.EXPECTED_BASH = "${pkgs.bashInteractive}/bin/bash";
        })
      ];
      commands = [
        ''test "$(command -v bash)" = "$EXPECTED_BASH"''
        "bash -c 'type -t bind' | grep -qx builtin"
      ];
    };
  };

  self.devTests.shell-bash-interactive-disabled = {
    flake = true;
    value = {
      modules = [
        ({ pkgs, ... }: {
          bashInteractive.enable = false;
          env.UNEXPECTED_BASH = "${pkgs.bashInteractive}/bin/bash";
        })
      ];
      commands = [
        ''test "$(command -v bash)" != "$UNEXPECTED_BASH"''
      ];
    };
  };

  self.devTests.shell-overlay = {
    flake = true;
    value = {
      modules = [
        ({ pkgs, lib, ... }: {
          packages = lib.optional pkgs.stdenv.hostPlatform.isLinux (
            pkgs.harasPackages.makeBubblewrapWrapper {
              name = "hello-wrapped";
              package = pkgs.hello;
            }
          );
        })
      ];
      commands = [
        ''if [ "$(uname)" = Linux ]; then test -e "$(command -v hello-wrapped)"; fi''
      ];
    };
  };

  self.devTests.shell-nixpkgs = {
    flake = true;
    value = {
      modules = [
        ({ pkgs, ... }: {
          nixpkgs.overlays = [
            (final: _prev: {
              example-overlay-package = final.hello;
            })
          ];
          packages = [ pkgs.example-overlay-package ];
        })
      ];
      commands = [ "hello --greeting overlay-ok" ];
    };
  };
}
