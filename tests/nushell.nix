{
  perSystem =
    { pkgs, lib, ... }:
    let
      app = pkgs.harasPackages.writeNushellApplication {
        name = "haraspkgs-nushell-check";
        runtimeInputs = [ pkgs.hello ];
        text = ''
          ^hello --greeting $env.HARASPKGS_CHECK
        '';
        environment.HARASPKGS_CHECK = "haraspkgs-nushell-ok";
      };

      libraryApp = pkgs.harasPackages.writeNushellApplication {
        name = "haraspkgs-nushell-library-check";
        libraries = [ ./fixtures/nushell-library ];
        text = ''
          use common.nu *

          print (greeting)
        '';
      };

      defaultsApp = pkgs.harasPackages.writeNushellApplication {
        name = "haraspkgs-nushell-defaults-check";
        environment.HARASPKGS_FORCED = "forced-value";
        defaultEnvironment.HARASPKGS_DEFAULT = "default-value";
        text = ''
          print $"($env.HARASPKGS_FORCED) ($env.HARASPKGS_DEFAULT)"
        '';
      };
    in
    {
      checks.nushell-write-application =
        pkgs.runCommand "haraspkgs-nushell-write-application" { }
          ''
            ${lib.getExe app} > "$out"
            grep -q "haraspkgs-nushell-ok" "$out"
          '';

      checks.nushell-libraries = pkgs.runCommand "haraspkgs-nushell-libraries" { } ''
        ${lib.getExe libraryApp} > "$out"
        grep -q "haraspkgs-library-ok" "$out"
      '';

      checks.nushell-default-environment =
        pkgs.runCommand "haraspkgs-nushell-default-environment" { }
          ''
            test "$(${lib.getExe defaultsApp})" = "forced-value default-value"
            test "$(HARASPKGS_DEFAULT=custom ${lib.getExe defaultsApp})" = "forced-value custom"
            test "$(HARASPKGS_FORCED=other ${lib.getExe defaultsApp})" = "forced-value default-value"
            touch "$out"
          '';
    };
}
