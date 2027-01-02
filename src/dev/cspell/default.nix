{ selfLib, ... }:

{
  self.devModules.cspell = {
    self = false;
    flake = true;
    value =
      {
        config,
        lib,
        options,
        pkgs,
        ...
      }:
      let
        namespace = selfLib.overlays.namespace;

        script = pkgs.${namespace}.writeNushellApplication {
          name = "dev-cspell-scope";
          runtimeInputs = [
            pkgs.fd
            pkgs.ripgrep
          ];
          text = builtins.readFile ./scope.nu;
        };

        package = pkgs.${namespace}.makeBubblewrapWrapper {
          name = "dev-cspell-scope";
          package = script;
          arguments = [
            # by path, so that a wrapped cspell on `PATH` is not picked up
            "--cspell"
            (lib.getExe config.cspell.package)
            "--cspell-arguments"
            (builtins.toJSON config.cspell.arguments)
            "--shared-files"
            (builtins.toString config.cspell.sharedFiles)
            "--files-without-comments"
            (builtins.toJSON config.cspell.filesWithoutComments)
          ];
        };

        integrations = lib.optionalAttrs (options ? check) {
          check.checks.cspell-scope = {
            packages = [ package ];
            commands = "dev-cspell-scope";
          };
        };
      in
      {
        options.cspell = {
          enable = lib.mkEnableOption "the check of where cspell words are listed";

          package = lib.mkPackageOption pkgs "cspell" { };

          arguments = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            example = [ "--dot" ];
            description = ''
              More arguments for `cspell lint`. Give the ones your spelling
              check uses, so that both read the same files.
            '';
          };

          sharedFiles = lib.mkOption {
            type = lib.types.ints.positive;
            default = 2;
            description = ''
              How many files have to use a word before it belongs in a word list
              and not in a comment in each file.
            '';
          };

          filesWithoutComments = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "*.json"
              "*.lock"
            ];
            description = ''
              Names of files that cannot hold a comment, as globs. Their words
              belong in a word list.
            '';
          };
        };

        config = lib.mkIf config.cspell.enable (
          {
            packages = [ package ];
          }
          // integrations
        );
      };
  };
}
