{
  selfLib,
  ...
}:

{
  self.overlays.overlays.mcp-server-filesystem-bwrap = {
    flake = true;
    value =
      final: prev:
      let
        package = final.callPackage (
          {
            nixpakModule ? { },
          }:
          let
            launcher = selfLib.nixpak.makeLauncher {
              pkgs = final;
              package = final.mcp-server-filesystem;
              modules = [
                selfLib.nixpak.modules.local
                nixpakModule
              ];
            };
          in
          final.writeShellApplication {
            name = "mcp-server-filesystem-bwrap";
            text = ''
              mkdir -p "$FS_BASE_DIR"
              exec ${final.lib.getExe launcher} \
                --bind "$FS_BASE_DIR" "$FS_BASE_DIR" \
                --chdir "$FS_BASE_DIR" \
                --setenv HOME "$FS_BASE_DIR" \
                -- "$FS_BASE_DIR" "$@"
            '';
            meta = {
              description = "mcp-server-filesystem wrapped with bubblewrap";
              mainProgram = "mcp-server-filesystem-bwrap";
            };
          }
        ) { };
      in
      final.lib.optionalAttrs final.stdenv.hostPlatform.isLinux {
        mcp-server-filesystem-bwrap = package;
      };
  };
}
