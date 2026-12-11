# NOTE: bash and not Nushell, because `bwrap` reads the mounts from a file
# descriptor, which Nushell cannot open

# Only the sandbox of the app gets the extra mounts. nixpak starts that one with
# `--info-fd`, and the one of its D-Bus proxy without it.
if [ "${1:-}" = --info-fd ] && [ -n "${HARASPKGS_BWRAP_MOUNTS:-}" ]; then
  exec 9<"$HARASPKGS_BWRAP_MOUNTS"
  "$coreutils/bin/rm" -f "$HARASPKGS_BWRAP_MOUNTS"
  exec "$bwrap" --args 9 "$@"
fi

exec "$bwrap" "$@"
