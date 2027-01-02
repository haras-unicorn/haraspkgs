# cspell:ignore unsetenv
# NOTE: bash and not Nushell, because this runs in front of every wrapped command
# and bash is already there

mounts=(--unsetenv HARASPKGS_BWRAP_MOUNTS --tmpfs /tmp)
while [ "$1" != -- ]; do
  mounts+=("$1")
  shift
done
shift

# nixpak keeps its state here and fails without it
if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
  XDG_RUNTIME_DIR="${TMPDIR:-/tmp}/haraspkgs-runtime-$UID"
  "$coreutils/bin/mkdir" -p -m 700 "$XDG_RUNTIME_DIR"
  # /tmp is shared, so another user may have made it first
  if [ -L "$XDG_RUNTIME_DIR" ] || [ ! -O "$XDG_RUNTIME_DIR" ]; then
    echo "$XDG_RUNTIME_DIR is not a directory of this user" >&2
    exit 1
  fi
  export XDG_RUNTIME_DIR
  mounts+=(--unsetenv XDG_RUNTIME_DIR)
fi

HARASPKGS_BWRAP_MOUNTS="$("$coreutils/bin/mktemp")"
export HARASPKGS_BWRAP_MOUNTS
printf '%s\0' "${mounts[@]}" >"$HARASPKGS_BWRAP_MOUNTS"

exec "$sandboxed" "$@"
