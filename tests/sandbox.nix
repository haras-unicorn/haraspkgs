{ selfLib, ... }:

{
  perSystem =
    { pkgs, lib, ... }:
    let
      makeBubblewrapWrapper = pkgs.harasPackages.makeBubblewrapWrapper;

      local = makeBubblewrapWrapper {
        name = "run-local";
        package = pkgs.bash;
        files = {
          "provided.txt".text = "provided\n";
          "~/.cache/probe".mode = "rw";
        };
      };

      network = makeBubblewrapWrapper {
        name = "run-network";
        package = pkgs.bash;
        network = true;
      };

      overridden = makeBubblewrapWrapper {
        name = "run-overridden";
        package = pkgs.bash;
        nixpakModule =
          { sloth, ... }:
          {
            bubblewrap.bind.rw = [ (sloth.concat' sloth.homeDir "/shared") ];
          };
      };

      appLauncher = selfLib.nixpak.makeAppLauncher {
        inherit pkgs;
        package = pkgs.bash;
        modules = [
          (
            { sloth, ... }:
            {
              bubblewrap.bind.ro = [ (sloth.concat' sloth.homeDir "/extra") ];
            }
          )
        ];
      };

      app = pkgs.writeShellScriptBin "run-app" ''
        exec ${lib.getExe appLauncher} \
          --bind "$HOME/data" "$HOME/data" \
          --ro-bind "$HOME/documents" "$HOME/documents" \
          -- "$@"
      '';

      # Runs on a session bus with a stand-in for the desktop portal and one
      # other service.
      appSession = pkgs.writeShellScript "app-session" ''
        set -eu
        fail() {
          echo "$1" >&2
          exit 1
        }

        call() {
          dbus-send --session --print-reply --reply-timeout=5000 --dest="$1" \
            /org/freedesktop/portal/desktop "$2"
        }

        call_inside() {
          run-app -c '${lib.getExe' pkgs.dbus "dbus-send"} --session \
            --print-reply --reply-timeout=5000 --dest="$0" \
            /org/freedesktop/portal/desktop "$1"' "$1" "$2"
        }

        portal=org.freedesktop.portal.Desktop
        other=org.example.Other
        open=org.freedesktop.portal.FileChooser.OpenFile
        screenshot=org.freedesktop.portal.Screenshot.Screenshot

        dbus-test-tool echo --name="$portal" &
        dbus-test-tool echo --name="$other" &
        until call "$portal" "$screenshot" && call "$other" "$open"; do
          sleep 0.1
        done

        call_inside "$portal" "$open" || fail "the file chooser is blocked"
        if call_inside "$portal" "$screenshot"; then
          fail "another portal is open"
        fi
        if call_inside "$other" "$open"; then
          fail "another service is open"
        fi

        run-app -c 'test ! -e "$HOME/secret"' || fail "home is not empty"
        run-app -c 'test -z "''${SECRET:-}"' || fail "the environment leaks"
        run-app -c 'test ! -e "$XDG_RUNTIME_DIR/secret"' \
          || fail "the runtime directory is shared"
        run-app -c 'echo kept > "$HOME/data/file"'
        grep -qx kept "$HOME/data/file" || fail "data is not kept"
        if run-app -c 'echo changed > "$HOME/documents/file"'; then
          fail "a read-only directory is writable"
        fi
        run-app -c 'test -d "$HOME/extra"' || fail "the module is ignored"
      '';

      # Wrappers skip the sandbox inside a Nix build, so this hides that it is
      # one.
      sandboxCheck =
        name: inputs: commands:
        pkgs.runCommand "haraspkgs-${name}-check" { nativeBuildInputs = inputs; } ''
          unset NIX_BUILD_TOP
          fail() {
            echo "$1" >&2
            exit 1
          }
          ${commands}
          touch "$out"
        '';
    in
    {
      checks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        sandbox =
          sandboxCheck "sandbox"
            [
              local
              network
              overridden
            ]
            ''

              export HOME="$PWD/home"
              mkdir -p "$HOME/shared" project
              echo secret > "$HOME/secret"
              touch /tmp/outside
              cd project
              touch flake.nix

              run-local -c 'echo written > written'
              grep -qx written written || fail "the project is not writable"

              run-local -c 'grep -qx secret "$HOME/secret"' || fail "home is not readable"
              if run-local -c 'echo changed > "$HOME/secret"'; then
                fail "home is writable"
              fi

              run-local -c 'echo cached > "$HOME/.cache/probe/file"'
              grep -qx cached "$HOME/.cache/probe/file" || fail "rw home file"

              run-local -c 'grep -qx provided provided.txt' || fail "no provided file"
              test ! -e provided.txt || fail "the provided file stayed behind"

              run-local -c 'test ! -e /tmp/outside' || fail "/tmp is shared"

              outside="$(readlink /proc/self/ns/net)"
              test "$(run-local -c 'readlink /proc/self/ns/net')" != "$outside" \
                || fail "the local sandbox has the network"
              test "$(run-network -c 'readlink /proc/self/ns/net')" = "$outside" \
                || fail "the network sandbox has no network"

              run-overridden -c 'echo yes > "$HOME/shared/file"' \
                || fail "the module does not win over the wrapper mounts"
              grep -qx yes "$HOME/shared/file" || fail "the override is not shared"

              test "$(echo piped | run-local -c 'cat')" = piped || fail "stdin is lost"

              status=0
              run-local -c 'exit 3' || status=$?
              test "$status" -eq 3 || fail "the exit status is lost"
            '';

        sandbox-app = sandboxCheck "sandbox-app" [ app pkgs.dbus ] ''
          export HOME="$PWD/home"
          export XDG_RUNTIME_DIR=/tmp/runtime
          export SECRET=secret
          mkdir -p "$HOME/data" "$HOME/documents" "$HOME/extra"
          mkdir -m 700 "$XDG_RUNTIME_DIR"
          echo secret > "$HOME/secret"
          touch "$XDG_RUNTIME_DIR/secret"

          dbus-run-session \
            --config-file=${pkgs.dbus}/share/dbus-1/session.conf \
            -- ${appSession}
        '';

        sandbox-mcp =
          sandboxCheck "sandbox-mcp" [ pkgs.harasPackages.mcp-server-filesystem-bwrap ]
            ''
              FS_BASE_DIR="$PWD/served" mcp-server-filesystem-bwrap </dev/null \
                || fail "the filesystem server did not start"
            '';
      };
    };
}
