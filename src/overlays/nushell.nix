{
  self.overlays.overlays.nushell = {
    flake = true;
    value = final: _prev: {
      writeNushellApplication =
        {
          name,
          runtimeInputs ? [ ],
          text ? "",
          environment ? { },
          defaultEnvironment ? { },
          libraries ? [ ],
        }:
        let
          path = builtins.concatStringsSep "\n    " (
            builtins.map (input: "\"${input}/bin\"") runtimeInputs
          );

          environmentLines = builtins.concatStringsSep "\n    " (
            final.lib.mapAttrsToList (
              key: value: "$env.${key} = ${builtins.toJSON (builtins.toString value)}"
            ) environment
          );

          defaultEnvironmentLines = builtins.concatStringsSep "\n    " (
            final.lib.mapAttrsToList (
              key: value:
              "$env.${key} = ($env.${key}? | default ${builtins.toJSON (builtins.toString value)})"
            ) defaultEnvironment
          );

          libraryDirs = builtins.concatStringsSep " " (
            builtins.map (library: "r#'${library}'#") libraries
          );

          libraryLine = final.lib.optionalString (
            libraries != [ ]
          ) "const NU_LIB_DIRS = [${libraryDirs}]";

          wrapped = final.writeText "${name}.nu" ''
            #!${final.lib.getExe final.nushell}

            ${libraryLine}

            export-env {
              $env.PATH ++= [
                ${path}
              ]
              ${environmentLines}
              ${defaultEnvironmentLines}
            }

            ${text}
          '';
        in
        final.runCommand name
          {
            nativeBuildInputs = [ final.nushell ];
            meta.mainProgram = name;
          }
          ''
            nu --commands "nu-check --debug ${wrapped}"
            mkdir -p $out/bin
            install -m755 ${wrapped} $out/bin/${name}
          '';
    };
  };
}
