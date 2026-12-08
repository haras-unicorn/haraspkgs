# Add a contributing file

The `contributing` module writes a `CONTRIBUTING.md` through the `file` module.

## Enable it

```nix
{
  self.devShells.default.value = {
    contributing.enable = true;
  };
}
```

## Enter the shell

```console
$ nix develop
> writing
write CONTRIBUTING.md
$ sed -n '1,3p' CONTRIBUTING.md
# Contributing

Everything you need is in the dev shell. Enter it:
```

The default text only says to enter the dev shell and to run `dev --help`,
because everything else a contributor does happens through the shell. Commit the
generated file, because GitHub reads it before the shell exists.

Next, read
[how to configure the contributing file](../../guides/dev/contributing.md) and
the [contributing reference](../../reference/dev/contributing.md).
