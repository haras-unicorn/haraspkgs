# cspell:ignore qzunused qzsingle qzshared qzdata qzfolder qztwice qzfine qzoff
# cspell:ignore qzstale qzoutside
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

          config() {
            printf '%s\n' \
              'version: "0.2"' \
              "words: [$1]" \
              'overrides:' \
              '  - filename: "sub/**"' \
              "    words: [$2]" \
              > cspell.yaml
          }

          config 'qzunused, qzsingle, qzshared, qzdata, qzfolder, qzoff' \
            'qzstale, qzoutside'

          echo qzsingle > one.txt
          echo qzshared qzoutside > a.txt
          echo qzshared qzoutside > b.txt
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

          override='the override for sub/** in cspell.yaml'
          printf '%s\n' \
            "qzfolder: listed in cspell.yaml; belongs in $override" \
            'qzoff: listed in cspell.yaml; belongs nowhere, remove it' \
            "qzoutside: listed in $override; belongs in cspell.yaml" \
            'qzsingle: listed in cspell.yaml; belongs in a comment in one.txt' \
            "qzstale: listed in $override; belongs nowhere, remove it" \
            'qztwice: listed in a comment in c.txt, a comment in d.txt; belongs in cspell.yaml' \
            'qzunused: listed in cspell.yaml; belongs nowhere, remove it' \
            > ../expected
          diff ../expected ../actual

          config 'qzshared, qzoutside, qzdata, qztwice' 'qzfolder'
          { comment ignoreWords qzsingle; echo qzsingle; } > one.txt
          echo qztwice > c.txt
          echo qztwice > d.txt
          dev-cspell-scope

          printf 'version: "0.2"\n' > sub/cspell.yaml
          status=0
          dev-cspell-scope 2> ../actual || status=$?
          test "$status" -eq 1
          grep -q '^sub/cspell.yaml: there can only be one' ../actual
        ''
      ];
    };
  };
}
