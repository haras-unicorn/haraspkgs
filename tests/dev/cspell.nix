# cspell:ignore qzunused qzsingle qzshared qzdata qzfolder qztwice qzfine
{
  self.devTests.cspell-scope = {
    flake = true;
    value = {
      modules = [ { cspell.enable = true; } ];
      commands = [
        ''
          mkdir probe probe/sub
          cd probe

          # written through `printf`, so that the check of this repository does
          # not read them as its own comments
          comment() {
            printf '# %s:ignore %s\n' cspell "$1"
          }

          printf 'version: "0.2"\nwords: [%s]\n' \
            'qzunused, qzsingle, qzshared, qzdata, qzfolder' > cspell.yaml
          printf 'version: "0.2"\nwords: []\n' > sub/cspell.yaml

          echo qzsingle > one.txt
          echo qzshared > a.txt
          echo qzshared > b.txt
          echo '{ "key": "qzdata" }' > data.json
          echo qzfolder > sub/a.txt
          echo qzfolder > sub/b.txt
          { comment qztwice; echo qztwice; } > c.txt
          { comment qztwice; echo qztwice; } > d.txt
          { comment qzfine; echo qzfine; } > e.txt

          status=0
          dev-cspell-scope 2> ../actual || status=$?
          test "$status" -eq 1

          printf '%s\n' \
            'qzfolder: listed in cspell.yaml; belongs in sub/cspell.yaml' \
            'qzsingle: listed in cspell.yaml; belongs in a comment in one.txt' \
            'qztwice: listed in a comment in c.txt, a comment in d.txt; belongs in cspell.yaml' \
            'qzunused: listed in cspell.yaml; belongs nowhere, remove it' \
            > ../expected
          diff ../expected ../actual

          printf 'version: "0.2"\nwords: [qzshared, qzdata, qztwice]\n' \
            > cspell.yaml
          printf 'version: "0.2"\nwords: [qzfolder]\n' > sub/cspell.yaml
          { comment qzsingle; echo qzsingle; } > one.txt
          echo qztwice > c.txt
          echo qztwice > d.txt
          dev-cspell-scope
        ''
      ];
    };
  };
}
