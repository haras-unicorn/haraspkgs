# cspell:ignore learnharness
{ selfLib, ... }:

{
  self.overlays.overlays.learnharness = {
    flake = true;
    value =
      final: prev:
      let
        learnharness = final.appimageTools.wrapType2 rec {
          pname = "learnharness";
          version = "0.6.1";

          src = final.fetchurl {
            url = "https://github.com/amosblomqvist/learnharness/releases/download/v${version}/LearnHarness-${version}-x86_64.AppImage";
            hash = "sha256-uKAz63QhZ3iT2W5JiLMBU/3+T8bw3EVveUcWG7oEG5g=";
          };

          meta = {
            description = "LearnHarness uses AI agents to plan and teach lessons from your current understanding to your goal.";
            homepage = "https://github.com/amosblomqvist/learnharness";
            license = final.lib.licenses.agpl3Plus;
            platforms = [ "x86_64-linux" ];
          };
        };
      in
      {
        inherit learnharness;
      }
      // prev.lib.optionalAttrs (prev.stdenv.hostPlatform.system == "x86_64-linux") {
        learnharness-bwrap = final.callPackage (
          {
            learnharness,
            nixpakModule ? { },
          }:
          let
            launcher = selfLib.nixpak.makeAppLauncher {
              pkgs = final;
              package = learnharness;
              modules = [
                { bubblewrap.env.ELECTRON_OZONE_PLATFORM_HINT = "wayland"; }
                nixpakModule
              ];
            };
          in
          final.writeShellApplication {
            name = "learnharness-bwrap";
            runtimeInputs = [ final.coreutils ];
            # The app keeps its own files under the configuration directory.
            # Its file tools are always on, so it can only read the workspace.
            text = ''
              settings="''${XDG_CONFIG_HOME:-$HOME/.config}/LearnHarness"
              workspace="''${XDG_DATA_HOME:-$HOME/.local/share}/LearnHarness"
              mkdir -p "$settings" "$workspace"
              exec ${final.lib.getExe launcher} \
                --bind "$settings" "$settings" \
                --ro-bind "$workspace" "$workspace" \
                -- "$@"
            '';
            meta = {
              description = "LearnHarness wrapped with bubblewrap";
              mainProgram = "learnharness-bwrap";
            };
          }
        ) { inherit learnharness; };
      };
  };
}
