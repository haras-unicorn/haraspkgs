# cspell:ignore qzunused qzsingle qzshared qzdata qzfolder qztwice qzfine qzoff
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
            printf '# %s:%s %s\n' cspell "$1" "$2"
          }

          printf 'version: "0.2"\nwords: [%s]\n' \
            'qzunused, qzsingle, qzshared, qzdata, qzfolder, qzoff' > cspell.yaml
          printf 'version: "0.2"\nwords: []\n' > sub/cspell.yaml

          echo qzsingle > one.txt
          echo qzshared > a.txt
          echo qzshared > b.txt
          echo '{ "key": "qzdata" }' > data.json
          echo qzfolder > sub/a.txt
          echo qzfolder > sub/b.txt
          { comment ignore qztwice; echo qztwice; } > c.txt
          { comment words qztwice; echo qztwice; } > d.txt
          { comment ignore-words qzfine; echo qzfine; } > e.txt
          printf 'qzoff # %s:disable-line\n' cspell > f.txt

          status=0
          dev-cspell-scope 2> ../actual || status=$?
          test "$status" -eq 1

          printf '%s\n' \
            'qzfolder: listed in cspell.yaml; belongs in sub/cspell.yaml' \
            'qzoff: listed in cspell.yaml; belongs nowhere, remove it' \
            'qzsingle: listed in cspell.yaml; belongs in a comment in one.txt' \
            'qztwice: listed in a comment in c.txt, a comment in d.txt; belongs in cspell.yaml' \
            'qzunused: listed in cspell.yaml; belongs nowhere, remove it' \
            > ../expected
          diff ../expected ../actual

          printf 'version: "0.2"\nwords: [qzshared, qzdata, qztwice]\n' \
            > cspell.yaml
          printf 'version: "0.2"\nwords: [qzfolder]\n' > sub/cspell.yaml
          { comment ignoreWords qzsingle; echo qzsingle; } > one.txt
          echo qztwice > c.txt
          echo qztwice > d.txt
          dev-cspell-scope
        ''
      ];
    };
  };
}
