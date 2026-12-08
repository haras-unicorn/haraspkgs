# Add Nushell to the shell

The `nushell` module adds Nushell to the shell and tells it where the
repository's Nushell libraries are.

## Enable it

```nix
{
  self.devShells.default.value = {
    nushell = {
      enable = true;
      libraries = [ "src/nu" ];
    };
  };
}
```

## Enter the shell

Put a library in `src/nu/common.nu`:

```nu
export def greeting [] {
  "hello"
}
```

```console
$ nix develop
$ echo $NU_LIB_DIRS
/path/to/repository/src/nu
$ nu --commands 'use common.nu *; print (greeting)'
hello
```

Scripts built with `writeNushellApplication` can use the same library by passing
it as `libraries`, so they say `use common.nu *` in the shell and in the build.

Next, read [how to configure the libraries](../../guides/dev/nushell.md) and the
[Nushell module reference](../../reference/dev/nushell.md).
