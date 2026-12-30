# Assertions module

The `assertions` module is exported through `flake.devModules.assertions` and
included in the default dev module group.

## Options

<!-- markdownlint-disable MD013 -->

| Field        | Type          | Default | Description                             |
| ------------ | ------------- | ------- | --------------------------------------- |
| `assertions` | list of attrs | `[]`    | Each one has `assertion` and `message`. |

<!-- markdownlint-enable MD013 -->

## Behavior

The assertions are checked when the shell is built or entered, including by
`nix flake check`. Every failed message is listed at once. Reading the shell's
`passthru`, which the flake does to list its checks and packages, does not check
them.

## Related

- [Your first assertion](../../tutorials/dev/assertions.md)
- [Assert on a dev shell](../../guides/dev/assertions.md)
- [Where assertions are checked](../../explanation/dev/assertions.md)
- [devModule](../dev-module.md)
