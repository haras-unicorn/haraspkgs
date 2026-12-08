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
    in
    {
      checks.nushell-write-application = pkgs.runCommand "haraspkgs-nushell-write-application" { } ''
        ${lib.getExe app} > "$out"
        grep -q "haraspkgs-nushell-ok" "$out"
      '';

      checks.nushell-libraries = pkgs.runCommand "haraspkgs-nushell-libraries" { } ''
        ${lib.getExe libraryApp} > "$out"
        grep -q "haraspkgs-library-ok" "$out"
      '';
    };
}
