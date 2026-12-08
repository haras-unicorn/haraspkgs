# Configure Nushell libraries

The `nushell` module exports the library directories of the repository as
`NU_LIB_DIRS`.

## Share a library with built scripts

The shell and the build read the same directory. Point both at it:

```nix
{ pkgs, ... }:
{
  nushell = {
    enable = true;
    libraries = [ "src/nu" ];
  };

  packages = [
    (pkgs.harasPackages.writeNushellApplication {
      name = "deploy";
      libraries = [ ../nu ];
      text = ''
        use common.nu *

        print (greeting)
      '';
    })
  ];
}
```

`nushell.libraries` is relative to the repository root, because the shell
exports it. `libraries` of the application is a path in the flake, because the
build copies it into the store. They name the same directory.

## Add more than one directory

```nix
{
  nushell.libraries = [
    "src/nu"
    "src/nu-extra"
  ];
}
```

`NU_LIB_DIRS` lists them in this order, joined with `:`.

## Use another Nushell

```nix
{ pkgs, ... }:
{
  nushell.package = pkgs.nushell;
}
```

See the [Nushell module reference](../../reference/dev/nushell.md) for the full
option shape.
