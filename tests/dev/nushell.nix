{
  self.devTests.nushell = {
    flake = true;
    value = {
      modules = [
        {
          nushell = {
            enable = true;
            libraries = [
              "nu/first"
              "nu/second"
            ];
          };
        }
      ];
      commands = [
        ''test "$NU_LIB_DIRS" = "$PWD/nu/first:$PWD/nu/second"''
        "mkdir -p nu/first nu/second"
        ''echo 'export def greet-first [] { "first-ok" }' > nu/first/first.nu''
        ''echo 'export def greet-second [] { "second-ok" }' > nu/second/second.nu''
        ''test "$(nu --commands 'use first.nu *; use second.nu *; print $"(greet-first) (greet-second)"')" = "first-ok second-ok"''
      ];
    };
  };

  self.devTests.nushell-package = {
    flake = true;
    value = {
      modules = [
        (
          { pkgs, ... }:
          {
            nushell = {
              enable = true;
              package = pkgs.writeShellScriptBin "nu" "echo custom-nushell";
            };
          }
        )
      ];
      commands = [
        ''test "$(nu)" = custom-nushell''
        ''test -z "''${NU_LIB_DIRS:-}"''
      ];
    };
  };

  self.devTests.nushell-disabled = {
    flake = true;
    value = {
      modules = [ { nushell.libraries = [ "nu" ]; } ];
      commands = [
        "! command -v nu"
        ''test -z "''${NU_LIB_DIRS:-}"''
      ];
    };
  };
}
