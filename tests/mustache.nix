{
  perSystem =
    { pkgs, lib, ... }:
    let
      arguments = {
        name = "haraspkgs-mustache-check";
        text = ''
          host={{host}}
          raw={{{raw}}}
          {{#ports}}
          port={{.}}
          {{/ports}}
        '';
        vars = {
          host = "example.org";
          raw = "a&b";
          ports = [
            80
            443
          ];
        };
      };

      expected = ''
        host=example.org
        raw=a&b
        port=80
        port=443
      '';

      file = pkgs.harasPackages.renderMustache arguments;
      text = pkgs.harasPackages.renderMustacheText arguments;

      renderer = lib.getExe pkgs.harasPackages.mustacheRenderer;
    in
    {
      checks.mustache-renderer = pkgs.runCommand "haraspkgs-mustache-renderer" { } ''
        printf 'hidden-value' > secret
        cat > variables.toml <<EOF
        host = "example.org"
        token = "$PWD/secret"
        ports = [80, 443]
        EOF
        cat > template.mustache <<'EOF'
        host={{host}} token={{{token}}}{{#ports}} port={{.}}{{/ports}}
        EOF

        ${renderer} \
          --template template.mustache \
          --variables variables.toml \
          --out rendered.txt \
          --chown "$(id -u):$(id -g)" \
          --chmod 600
        test "$(cat rendered.txt)" = 'host=example.org token=hidden-value port=80 port=443'
        test "$(stat -c %a rendered.txt)" = 600

        # a mode without write permission, also over the file from before
        for token in first second; do
          ${renderer} \
            --template '{{token}}' \
            --variables "token = '$token'" \
            --out readonly.txt \
            --chmod 400
          test "$(cat readonly.txt)" = "$token"
          test "$(stat -c %a readonly.txt)" = 400
        done

        ${renderer} --template 'x' --variables 'a = 1' --out private.txt
        test "$(stat -c %a private.txt)" = 600

        if ${renderer} --template 'x' --variables 'a = 1' --out failed.txt \
          --chown no-such-user; then
          echo 'an unknown owner must fail the render' >&2
          exit 1
        fi
        test -z "$(find . -name '*failed.txt*')"

        ${renderer} \
          --template 'inline={{host}}' \
          --variables 'host = "inline.example.org"' \
          > inline.txt
        test "$(cat inline.txt)" = 'inline=inline.example.org'

        if ${renderer} --template '{{missing}}' --variables 'host = "x"'; then
          echo 'a missing variable must fail the render' >&2
          exit 1
        fi

        touch "$out"
      '';

      checks.mustache-render-file =
        pkgs.runCommand "haraspkgs-mustache-render-file" { }
          ''
            diff ${file} ${pkgs.writeText "expected" expected}
            touch "$out"
          '';

      checks.mustache-render-text =
        pkgs.runCommand "haraspkgs-mustache-render-text" { }
          ''
            diff ${pkgs.writeText "rendered" text} ${pkgs.writeText "expected" expected}
            touch "$out"
          '';
    };
}
