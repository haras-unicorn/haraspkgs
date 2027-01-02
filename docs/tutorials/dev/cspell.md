# Keep cspell words where they belong

The `cspell` module adds a check that tells you when a word sits in the wrong
word list. This tutorial moves one word out of the main list.

## Enable the check

```nix
{
  self.devShells.default.value = {
    cspell.enable = true;
  };
}
```

## List a word in the wrong place

Make a script that uses a word cspell does not know, at `hello.sh`:

```sh
echo zorblat
```

Then list that word in `cspell.yaml`:

```yaml
version: "0.2"
words:
  - zorblat
```

## Try it

Run the check at the root of the repository:

```console
$ nix develop
$ dev-cspell-scope
zorblat: listed in cspell.yaml; belongs in a comment in hello.sh
```

Only one file uses the word, so it does not need to be in the main list.

## Fix it

Remove the word from `cspell.yaml` and add a comment to `hello.sh`:

```sh
# cspell:ignore zorblat
echo zorblat
```

`dev-cspell-scope` now prints nothing. The same check runs in `dev check` and
`nix flake check` as `cspell-scope`.

Next, read [how to scope words](../../guides/dev/cspell.md) and the
[cspell reference](../../reference/dev/cspell.md).
