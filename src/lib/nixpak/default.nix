# cspell:ignore localtime
{ inputs, selfLib, ... }:

let
  # Shared by every profile. The values are defaults so that a wrapper can be
  # told otherwise. `/tmp` is not here: the launcher mounts it, so that it comes
  # before the mounts a wrapper adds at run time.
  base =
    { lib, ... }:
    {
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

  # nixpak adds `/etc/hosts` and `/etc/resolv.conf` by itself when the network
  # is on.
  networkFiles = [
    "/etc/nsswitch.conf"
    "/etc/ssl"
  ];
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
        dbus.enable = lib.mkDefault false;
        bubblewrap.network = lib.mkDefault false;
      };

    modules.network =
      { lib, ... }:
      {
        imports = [ base ];
        dbus.enable = lib.mkDefault false;
        bubblewrap = {
          network = lib.mkDefault true;
          bind.ro = networkFiles;
        };
      };

    # For a program with a window: the network, the GPU, Wayland and the file
    # chooser of the desktop. It gets no environment of the session, no audio,
    # and nothing else on D-Bus, because the session bus can start services
    # outside any sandbox.
    modules.app =
      {
        config,
        lib,
        sloth,
        ...
      }:
      let
        portal = "/org/freedesktop/portal/desktop";

        # The files picked in the chooser show up here.
        documents = sloth.concat' sloth.runtimeDir "/doc";
      in
      {
        imports = [ base ];

        dbus = {
          enable = lib.mkDefault true;
          rules.call."org.freedesktop.portal.Desktop" = [
            "org.freedesktop.portal.FileChooser.*@${portal}"
            "org.freedesktop.portal.Request.Close@${portal}/request/*"
            "org.freedesktop.DBus.Properties.Get@${portal}"
            "org.freedesktop.DBus.Properties.GetAll@${portal}"
          ];
        };

        gpu.enable = lib.mkDefault true;

        bubblewrap = {
          network = lib.mkDefault true;
          clearEnv = lib.mkDefault true;
          newSession = lib.mkDefault true;
          sockets.wayland = lib.mkDefault true;

          env = builtins.mapAttrs (_: lib.mkDefault) {
            HOME = sloth.homeDir;
            XDG_CACHE_HOME = sloth.xdgCacheHome;
            XDG_CONFIG_HOME = sloth.xdgConfigHome;
            XDG_DATA_HOME = sloth.xdgDataHome;
            XDG_RUNTIME_DIR = sloth.runtimeDir;
            XDG_SESSION_TYPE = "wayland";
            WAYLAND_DISPLAY = sloth.envOr "WAYLAND_DISPLAY" "wayland-0";
            GTK_USE_PORTAL = "1";
            PATH = "/run/current-system/sw/bin:/usr/bin:/bin";
            LANG = "C.UTF-8";
            SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
          };

          bind.ro = networkFiles ++ [
            "/run/current-system"
            "/etc/static"
            "/etc/fonts"
            "/etc/localtime"
            "/sys"
          ];

          bind.rw = [
            [
              (sloth.concat [
                documents
                "/by-app/"
                config.flatpak.appId
              ])
              documents
            ]
          ];

          # the NVIDIA driver does not go through `/dev/dri` alone
          bind.dev = [
            "/dev/nvidiactl"
            "/dev/nvidia-modeset"
            "/dev/nvidia-uvm"
            "/dev/nvidia-uvm-tools"
          ]
          ++ builtins.genList (index: "/dev/nvidia${builtins.toString index}") 4;
        };
      };

    # Like `makeLauncher` with the `app` profile. The home and runtime
    # directories start empty, so the arguments before `--` say what of them the
    # program gets.
    makeAppLauncher =
      {
        pkgs,
        package,
        modules,
      }:
      let
        lib = pkgs.lib;

        launcher = selfLib.nixpak.makeLauncher {
          inherit pkgs package;
          modules = [ selfLib.nixpak.modules.app ] ++ modules;
        };
      in
      pkgs.writeShellApplication {
        name = "${lib.getName package}-app-sandbox";
        text = ''
          exec ${lib.getExe launcher} \
            --tmpfs "$HOME" \
            --perms 0700 --tmpfs "''${XDG_RUNTIME_DIR:?}" \
            "$@"
        '';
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
