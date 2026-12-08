{
  self.overlays.overlays.github = {
    flake = true;
    value = final: _prev: {
      fetchgithubrelease =
        {
          name,
          repo,
          tag,
          files,
          hash ? final.lib.fakeHash,
          passthru ? { },
        }:
        final.stdenvNoCC.mkDerivation {
          inherit name;

          nativeBuildInputs = [
            final.curl
            final.cacert
          ];

          outputHashAlgo = "sha256";
          outputHashMode = "recursive";
          outputHash = hash;

          buildCommand = ''
            export SSL_CERT_FILE="${final.cacert}/etc/ssl/certs/ca-bundle.crt"
            mkdir -p "$out"
            for file in ${final.lib.escapeShellArgs files}; do
              curl --fail --location --silent --show-error \
                --output "$out/$file" \
                "https://github.com/${repo}/releases/download/${tag}/$file"
            done
          '';

          passthru = {
            inherit
              name
              repo
              tag
              files
              ;
          }
          // passthru;
        };
    };
  };
}
