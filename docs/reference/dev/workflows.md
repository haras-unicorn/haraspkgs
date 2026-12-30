# Workflows module

The `workflows` module is exported through `flake.devModules.workflows` and
included in the default group. It renders GitHub Actions workflows into
`.github/workflows/<name>.yaml` when the shell starts.

## Options

<!-- markdownlint-disable MD013 -->

| Field                          | Type            | Default                  | Description                                                     |
| ------------------------------ | --------------- | ------------------------ | --------------------------------------------------------------- |
| `workflows.<name>.name`        | string          | `<name>`                 | Workflow name written to the YAML.                              |
| `workflows.<name>.installable` | string or null  | `".#<name>"`             | Installable built by the base step. `null` skips the build.     |
| `workflows.<name>.on`          | attrs           | `{}`                     | GitHub Actions triggers.                                        |
| `workflows.<name>.permissions` | attrs of string | `{}`                     | Permissions; `contents = read` is added by the renderer.        |
| `workflows.<name>.env`         | attrs           | `{}`                     | Workflow-level environment variables.                           |
| `workflows.<name>.matrix`      | attrs or null   | `null`                   | Job matrix. An `os` matrix becomes `runs-on: ${{ matrix.os }}`. |
| `workflows.<name>.runsOn`      | string          | `"ubuntu-latest"`        | Runner used without an `os` matrix.                             |
| `workflows.<name>.jobName`     | string          | `"build"`                | Name of the generated job.                                      |
| `workflows.<name>.installNix`  | bool            | `true`                   | Add the `cachix/install-nix-action` step.                       |
| `workflows.<name>.maxJobs`     | int or null     | see below                | Derivations built at once. `null` keeps the action's default.   |
| `workflows.<name>.devShell`    | string or null  | `null`                   | Dev shell built with import from derivation banned.             |
| `workflows.<name>.steps`       | list of attrs   | `[]`                     | Extra steps appended after the base steps.                      |
| `workflows.<name>.jobs`        | attrs           | `{}`                     | Extra jobs merged with the generated job.                       |
| `workflows.<name>.cachix`      | attrs or null   | `haras`/`haras-releases` | Cachix step configuration. `null` skips it.                     |

<!-- markdownlint-enable MD013 -->

## Behavior

The base steps are checkout, Nix, Cachix, one runner step, and
`nix build --show-trace <installable>`. Extra `steps` are appended.

The runner step runs only when `installNix` is on and only on Linux runners. It
sets `kernel.apparmor_restrict_unprivileged_userns=0` where that setting exists.
KVM is enabled by `install-nix-action` itself, where the runner has it. The
`installNixExtraConfig` option defaults to the experimental features and
settings that `uid-range` builds need. The workflow is rendered with
`lib.generators.toYAML` and written by the `file` module, which formats it at
shell entry.

`devShell` adds a step, before the `installable` one, that builds what that dev
shell needs with import from derivation banned. A shell that passes can be
fetched from a cache as a whole, and the Cachix step pushes it there. The step
uses `nix print-dev-env`, so the shell hook does not run. The ban covers only
that step, so checks and packages may still import from derivation.

`maxJobs` is written as `max-jobs` before `installNixExtraConfig`, so a
`max-jobs` set there wins. It defaults to `1` when an enabled check of the same
shell has `podman.enable`, because several podman daemons at once are flaky on
CI, and to `null` otherwise. Checks written by hand, for example with
[`withPodman`](../podman.md), and dev tests are not detected, so set `maxJobs`
yourself for those.

When a workflow is declared, the module also exposes a `workflows` passthru
check. It compares each committed `.github/workflows/<name>.yaml` file with the
rendered output, so `nix flake check` fails when the committed copy drifts.

## Related

- [Add a GitHub workflow](../../guides/dev/workflows.md)
- [How workflows are generated](../../explanation/dev/workflows.md)
- [devModule](../dev-module.md)
