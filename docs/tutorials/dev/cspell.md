# Keep cspell words where they belong

The `cspell` module checks spelling, and tells you when a listed word sits in
the wrong place. This tutorial moves one word out of the main list.

## List a word in the wrong place

Enable the module and list a word:

```nix
{
  self.devShells.default.value = {
    cspell.enable = true;
    cspell.settings.words = [ "zorblat" ];
  };
}
```

Make a script that uses the word, at `hello.sh`:

```sh
echo zorblat
```

## Try it

```console
$ nix develop
$ dev-cspell
Comments to add or change
  hello.sh:1
    cspell:ignore zorblat

cspell.settings =
...
```

Only one file uses the word, so the check wants it in that file. The settings it
prints are yours without the word.

## Fix it

Add the comment to `hello.sh`, with the comment marker of that language:

```sh
# cspell:ignore zorblat
echo zorblat
```

Remove the word from `cspell.settings.words` and enter the shell again.
`dev-cspell` now prints nothing. The same check runs in `dev check` and
`nix flake check` as `cspell`.

Next, read [how to scope words](../../guides/dev/cspell.md) and the
[cspell reference](../../reference/dev/cspell.md).
