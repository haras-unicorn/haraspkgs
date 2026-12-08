{
  self.overlays.overlays.mustache = {
    flake = true;
    deps = [ "nushell" ];
    value =
      final: _prev:
      let
        renderMustache =
          {
            name,
            text,
            vars ? { },
          }:
          let
            template = final.writeText "${name}-template" text;
            data = final.writeText "${name}-vars.json" (builtins.toJSON vars);
          in
          final.runCommand name { nativeBuildInputs = [ final.mustache-go ]; } ''
            mustache --allow-missing-variables=false ${data} ${template} > "$out"
          '';

        renderMustacheText = args: builtins.readFile (renderMustache args);

        mustacheRenderer = final.harasPackages.writeNushellApplication {
          name = "mustache-renderer";
          runtimeInputs = [
            final.mustache-go
            final.coreutils
          ];
          text = builtins.readFile ./renderer.nu;
        };
      in
      {
        inherit renderMustache renderMustacheText mustacheRenderer;
      };
  };
}
