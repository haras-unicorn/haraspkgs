# cspell:ignore libgpg linuxdeploy Tauri
{ selfLib, ... }:

{
  self.overlays.overlays.jan-bwrap = {
    flake = true;
    value =
      final: prev:
      prev.lib.optionalAttrs (prev.stdenv.hostPlatform.system == "x86_64-linux") {
        jan-bwrap = final.callPackage (
          {
            jan,
            nixpakModule ? { },
          }:
          let
            version = final.lib.getVersion jan;

            # The AppImage of Jan starts through a hook of the linuxdeploy GTK
            # plugin that sets `GDK_BACKEND=x11`, and the sandbox has no X11.
            # The hook runs inside the app, so no environment variable beats it.
            # The build fails when the line is not there anymore.
            contents = final.appimageTools.extract {
              pname = "jan";
              inherit version;
              src = jan.src;
              postExtract = ''
                chmod --recursive u+w $out
                grep --recursive --null --files-with-matches \
                  --include=AppRun --include='*.sh' 'GDK_BACKEND=x11' $out \
                  | xargs --null sed --in-place 's/GDK_BACKEND=x11/GDK_BACKEND=wayland/'
              '';
            };

            wayland = final.appimageTools.wrapAppImage {
              pname = "jan";
              inherit version;
              src = contents;
              executableName = "Jan-Desktop";
              extraPkgs = packages: [ packages.libgpg-error ];
              meta.mainProgram = "Jan-Desktop";
            };

            launcher = selfLib.nixpak.makeAppLauncher {
              pkgs = final;
              package = wayland;
              modules = [ nixpakModule ];
            };
          in
          final.writeShellApplication {
            name = "jan-bwrap";
            runtimeInputs = [ final.coreutils ];
            # The data directory of Jan, and the ones the webview of its Tauri
            # app keeps for its identifier (`jan.ai.app`).
            text = ''
              config="''${XDG_CONFIG_HOME:-$HOME/.config}"
              cache="''${XDG_CACHE_HOME:-$HOME/.cache}"
              data="''${XDG_DATA_HOME:-$HOME/.local/share}"
              workspace="$data/Jan/workspace"
              directories=(
                "$data/Jan"
                "$data/jan.ai.app"
                "$config/jan.ai.app"
                "$cache/jan.ai.app"
              )
              mkdir -p "''${directories[@]}" "$workspace"
              binds=()
              for directory in "''${directories[@]}"; do
                binds+=(--bind "$directory" "$directory")
              done
              exec ${final.lib.getExe launcher} \
                "''${binds[@]}" \
                --chdir "$workspace" \
                -- "$@"
            '';
            meta = {
              description = "Jan wrapped with bubblewrap";
              mainProgram = "jan-bwrap";
            };
          }
        ) { };
      };
  };
}
