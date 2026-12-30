# Assert on a dev shell

## Reject options that do not go together

A dev module adds to `assertions` what it cannot express in its option types.

```nix
{ config, ... }:

{
  assertions = [
    {
      assertion = !(config.gitleaks.enable && !config.git.enable);
      message = "gitleaks.enable needs git.enable";
    }
  ];
}
```

The message is all a user sees, so name the options to change. For flake-level
checks, use `self.assertions` instead.

See the [assertions reference](../../reference/dev/assertions.md) for the full
option shape.
