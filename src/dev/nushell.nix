{ selfLib, ... }:

{
  self.devModules.nushell = {
    self = false;
    flake = true;
    value =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        nushell = config.nushell;

        libraryPath =
          library:
          if lib.hasPrefix "/" library then library else "$(flake-root)/${library}";

        libraryDirs = lib.concatMapStringsSep ":" libraryPath nushell.libraries;
      in
      {
        options.nushell = {
          enable = lib.mkEnableOption "Nushell in the shell";

          package = lib.mkOption {
            type = lib.types.package;
            default = pkgs.nushell;
            description = "Nushell package added to the shell.";
          };

          libraries = lib.mkOption {
            type = lib.types.listOf (lib.types.strMatching "[A-Za-z0-9._/-]+");
            default = [ ];
            description = ''
              Directories of Nushell libraries, relative to the repository root
              or absolute. The shell exports them as `NU_LIB_DIRS`, so Nushell
              and its language server resolve `use` statements in them.
            '';
          };
        };

        config = lib.mkIf nushell.enable {
          packages = [
            nushell.package
            pkgs.${selfLib.overlays.namespace}.flake-root
          ];

          shellHook = lib.mkIf (nushell.libraries != [ ]) ''
            export NU_LIB_DIRS="${libraryDirs}"
          '';
        };
      };
  };
}
