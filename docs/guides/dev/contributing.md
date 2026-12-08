# Configure a contributing file

The `contributing` module writes `CONTRIBUTING.md` through the `file` module.

## Use your own text

```nix
{
  contributing = {
    enable = true;
    text = ''
      # Contributing

      Enter the dev shell with `nix develop`, then run `dev check`.
    '';
  };
}
```

`text` replaces the default text. Write the repository layout and the commands a
contributor runs here, because they differ between repositories. The `file`
module formats the generated file at shell entry when the `format` module is
active.

## Change the path

```nix
{
  contributing.path = "docs/CONTRIBUTING.md";
}
```

The path is relative to the repository root. GitHub finds the file in the root,
in `docs/`, or in `.github/`.

See the [contributing reference](../../reference/dev/contributing.md) for the
full option shape.
