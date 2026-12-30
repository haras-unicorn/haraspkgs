{ lib, ... }:

{
  self.lib.workflows = {
    render =
      name: workflow:
      let
        jobName = workflow.jobName or "build";

        matrix = workflow.matrix or null;

        cachix = workflow.cachix or null;

        installable = workflow.installable or null;

        devShell = workflow.devShell or null;

        maxJobs = workflow.maxJobs or null;

        installNixStep = lib.optional (workflow.installNix or true) {
          uses = "cachix/install-nix-action@v31";
          "with".extra_nix_config =
            lib.optionalString (maxJobs != null) "max-jobs = ${builtins.toString maxJobs}\n"
            + (workflow.installNixExtraConfig or "");
        };

        cachixStep = lib.optional (cachix != null) {
          uses = "cachix/cachix-action@v15";
          "with" = lib.filterAttrs (_: value: value != null) {
            inherit (cachix) name;
            extraPullNames = cachix.extraPullNames or null;
            authToken = cachix.authToken or null;
          };
        };

        # Builds that need uid-range run containers, which need this setting on
        # the runner. It only exists on runners with the Ubuntu AppArmor
        # restriction. KVM is enabled by `install-nix-action` itself.
        runnerSteps = lib.optionals (workflow.installNix or true) [
          {
            name = "Allow unprivileged user namespaces";
            "if" = "runner.os == 'Linux'";
            run = ''
              if [ -e /proc/sys/kernel/apparmor_restrict_unprivileged_userns ]; then
                sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
              fi
            '';
          }
        ];

        # `print-dev-env` builds what the shell needs without running its hook,
        # which would rewrite generated files before later steps check them.
        devShellStep = lib.optional (devShell != null) {
          run = "nix print-dev-env --show-trace --option allow-import-from-derivation false .#${devShell} > /dev/null";
        };

        installableStep = lib.optional (installable != null) {
          run = "nix build --show-trace ${installable}";
        };

        baseSteps = [
          {
            uses = "actions/checkout@v4";
            "with".fetch-depth = 0;
          }
        ]
        ++ installNixStep
        ++ cachixStep
        ++ runnerSteps
        ++ devShellStep
        ++ installableStep
        ++ (workflow.steps or [ ]);

        baseJob = {
          "runs-on" =
            if matrix != null && matrix ? os then
              "\${{ matrix.os }}"
            else
              workflow.runsOn or "ubuntu-latest";
          steps = baseSteps;
        }
        // lib.optionalAttrs (matrix != null) {
          strategy.matrix = matrix;
        };

        rendered = {
          name = workflow.name or name;
          on = workflow.on or { };
          permissions = lib.recursiveUpdate { contents = "read"; } (
            workflow.permissions or { }
          );
          jobs = lib.recursiveUpdate { ${jobName} = baseJob; } (workflow.jobs or { });
        }
        // lib.optionalAttrs ((workflow.env or { }) != { }) {
          env = workflow.env;
        };
      in
      lib.generators.toYAML { } rendered + "\n";
  };
}
