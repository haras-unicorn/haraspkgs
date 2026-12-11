{ inputs, ... }:

let
  # Shared by every profile. The values are defaults so that a wrapper can be
  # told otherwise. `/tmp` is not here: the launcher mounts it, so that it comes
  # before the mounts a wrapper adds at run time.
  base =
    { lib, ... }:
    {
      dbus.enable = lib.mkDefault false;
      bubblewrap = {
        dieWithParent = lib.mkDefault true;
        bind.ro = [
          "/usr"
          "/bin"
          "/sbin"
          "/lib"
          "/lib64"
          "/etc/passwd"
          "/etc/group"
        ];
      };
    };
in
{
  self.lib.nixpak = {
    # Wrappers bind the directory this variable names into their private /tmp,
    # so a caller can share scratch files with the tool it wraps.
    scratchVariable = "HARASPKGS_TMPDIR";

    modules.local =
      { lib, ... }:
      {
        imports = [ base ];
        bubblewrap.network = lib.mkDefault false;
      };

    # nixpak adds `/etc/hosts` and `/etc/resolv.conf` by itself when the network
    # is on.
    modules.network =
      { lib, ... }:
      {
        imports = [ base ];
        bubblewrap = {
          network = lib.mkDefault true;
          bind.ro = [
            "/etc/nsswitch.conf"
            "/etc/ssl"
          ];
        };
      };

    # Returns a program that runs `package` in a nixpak sandbox made of
    # `modules`. It takes `bwrap` arguments up to `--`, for the mounts that are
    # only known at run time, and the arguments of the package after it.
    #
    # nixpak orders its mounts by kind (writable, read-only, tmpfs) and has no
    # option for overlays, so those arguments go in front of everything nixpak
    # mounts, through the `bwrap` it is given. The modules therefore win over
    # them.
    makeLauncher =
      {
        pkgs,
        package,
        modules,
      }:
      let
        lib = pkgs.lib;

        coreutils = "${pkgs.coreutils}";

        script =
          name: file: variables:
          pkgs.writeShellApplication {
            inherit name;
            text = lib.toShellVars variables + "\n" + builtins.readFile file;
          };

        bwrap = script "bwrap" ./bwrap.bash {
          inherit coreutils;
          bwrap = lib.getExe pkgs.bubblewrap;
        };

        sandboxed =
          (inputs.nixpak.lib.nixpak { inherit lib pkgs; } {
            config = {
              imports = modules;
              app.package = lib.getBin package;
              bubblewrap.package = bwrap;
            };
          }).config.script;
      in
      script "${lib.getName package}-sandbox" ./launch.bash {
        inherit coreutils;
        sandboxed = lib.getExe sandboxed;
      };
  };
}
