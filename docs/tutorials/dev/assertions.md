# Your first assertion

The `assertions` module stops a dev shell that is configured wrong, with a
message that says why.

## Add one

```nix
{
  self.devShells.default.value = {
    assertions = [
      {
        assertion = false;
        message = "this shell is not ready yet";
      }
    ];
  };
}
```

## Enter the shell

```console
$ nix develop
error:
       Failed assertions:
       - this shell is not ready yet
```

Set `assertion = true;` and the shell starts again. A real assertion compares
options, such as whether two of them are set together.

Next, read [how to assert on options](../../guides/dev/assertions.md) and the
[assertions reference](../../reference/dev/assertions.md).
