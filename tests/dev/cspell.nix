# cspell:ignore qzunused qzsingle qzshared qzdata qzfolder qztwice qzfine qzoff
# cspell:ignore qzstale qzoutside qztypo qzmark qzowner
let
  # A repository of its own inside the copy, so that only these files are
  # checked. Comments are written through `printf`, so that the check of this
  # repository does not read them as its own.
  probe = ''
    mkdir probe probe/sub
    cd probe
    touch flake.nix

    comment() {
      printf '# %s:%s %s\n' cspell "$1" "$2"
    }

    echo qzshared qzoutside > a.txt
    echo qzshared qzoutside > b.txt
    echo '{ "key": "qzdata" }' > data.json
    echo qzfolder > sub/a.txt
    echo qzfolder > sub/b.txt
    { comment ignore-words qzfine; echo qzfine; } > e.txt
    { printf '<!-- %s:ignore qzmark -->\n' cspell; echo qzmark; } > h.md
    printf 'qzoff # %s:disable-line\n' cspell > f.txt
    { comment ignore qzowner; echo "qzowner's"; } > i.txt
  '';
in
{
  self.devTests.cspell = {
    flake = true;
    value = {
      modules = [
        {
          cspell.enable = true;
          cspell.settings = {
            words = [
              "qzunused"
              "qzsingle"
              "qzshared"
              "qzdata"
              "qzfolder"
              "qzoff"
            ];
            overrides = [
              {
                filename = "sub/**";
                words = [
                  "qzstale"
                  "qzoutside"
                ];
              }
            ];
          };
        }
      ];
      commands = [
        ''
          ${probe}
          echo qzsingle > one.txt
          { comment ignore qztwice; echo qztwice; } > c.txt
          { comment words qztwice; echo qztwice; } > d.txt
          echo qztypo > g.txt

          status=0
          dev-cspell 2> ../actual || status=$?
          test "$status" -eq 1

          {
            printf '%s\n' \
              'Spelling' \
              '  g.txt:1:1  qztypo' \
              "" \
              'Comments to add or change' \
              '  c.txt: remove the ignore comment' \
              '  d.txt: remove the ignore comment' \
              '  one.txt:1'
            printf '    %s:ignore qzsingle\n' cspell
            printf '%s\n' "" 'cspell.settings ='
            printf '# %s:disable\n' cspell
            printf '%s\n' \
              '{' \
              '  overrides = [' \
              '    {' \
              '      filename = "sub/**";' \
              '      words = [ "qzfolder" ];' \
              '    }' \
              '  ];' \
              '  version = "0.2";' \
              '  words = [' \
              '    "qzdata"' \
              '    "qzoutside"' \
              '    "qzshared"' \
              '    "qztwice"' \
              '  ];' \
              '}'
            printf '# %s:enable\n' cspell
            echo ';'
          } > ../expected

          # the suggestions depend on the dictionaries
          sed 's/\(qztypo\) (.*)$/\1/' ../actual | diff ../expected -

          mkdir other
          echo qzshared > other/a.txt
          printf 'version: "0.2"\n' > other/cspell.yaml
          status=0
          dev-cspell 2> ../actual || status=$?
          test "$status" -eq 1
          grep -q '^other/cspell.yaml: there can only be one' ../actual
        ''
      ];
    };
  };

  # what the test above proposes passes
  self.devTests.cspell-fixed = {
    flake = true;
    value = {
      modules = [
        {
          cspell.enable = true;
          cspell.settings = {
            overrides = [
              {
                filename = "sub/**";
                words = [ "qzfolder" ];
              }
            ];
            words = [
              "qzdata"
              "qzoutside"
              "qzshared"
              "qztwice"
            ];
          };
        }
      ];
      commands = [
        ''
          ${probe}
          { comment ignore qzsingle; echo qzsingle; } > one.txt
          echo qztwice > c.txt
          echo qztwice > d.txt

          cd sub
          dev-cspell
        ''
      ];
    };
  };
}
