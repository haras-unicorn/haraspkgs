# cspell:ignore qzsentinel

# The file names and the comments that cspell reads words from.
const config_names = [
  ".cspell.json"
  "cspell.json"
  ".cSpell.json"
  "cSpell.json"
  "cspell.yaml"
  "cspell.yml"
  "cspell.config.json"
  "cspell.config.yaml"
  "cspell.config.yml"
]
const directive = '(?i)(?:c?spell|spell-?checker)::?[ \t]*(?:ignore|words?)[ \t]+'

# An unknown word added to a file, which shows whether cspell reads that file.
const sentinel = "qzsentinel"

# Checks that every word cspell was told about is listed in the narrowest place
# that covers all of its uses.
def "main" [
  --cspell: string # Path of the cspell program
  --cspell-arguments: string # JSON list of more arguments for `cspell lint`
  --shared-files: int # Files that use a word before it belongs in a list
  --files-without-comments: string # JSON list of globs of their names
] {
  let copy = mktemp --directory
  copy-checkout $copy

  let problems = do {
    cd $copy
    misplaced-words $cspell ($cspell_arguments | from json) $shared_files (
      $files_without_comments | from json
    )
  }

  rm --recursive --force $copy

  if ($problems | is-empty) {
    return
  }

  print --stderr ($problems | str join "\n")
  exit 1
}

# Must run in a copy of the checkout, because it takes the word lists out of the
# files to see where cspell needs each word.
def "misplaced-words" [
  cspell: string
  cspell_arguments: list<string>
  shared_files: int
  comment_free_patterns: list<string>
]: nothing -> list<string> {
  let configs = find-configs
  let comments = find-comments ($configs | get path)
  let comment_free = $comment_free_patterns
    | each {|pattern| list-files --glob $pattern }
    | flatten

  for config in $configs {
    remove-config-words $config.path
  }
  for path in ($comments | get path) {
    remove-comment-words $path
  }

  let usages = unknown-words $cspell $cspell_arguments
  let checked = $usages | where word == $sentinel | get path

  let listings = (
    $configs
    | each {|config|
      $config.words | each {|word| { word: $word, place: $config.path } }
    }
    | flatten
  ) ++ (
    $comments
    | where path in $checked
    | each {|comment|
      $comment.words
      | each {|word| { word: $word, place: (comment-place $comment.path) } }
    }
    | flatten
  )

  $listings
  | where word !~ '[*!~+]'
  | insert key {|listing| $listing.word | str lowercase }
  | group-by key --to-table
  | each {|group|
    let files = $usages | where word == $group.key | get path | uniq | sort
    let listed = $group.items | get place | uniq | sort
    let expected = (
      expected-places $files $configs $comment_free $shared_files
    )

    if $listed != $expected {
      let belongs = if ($expected | is-empty) {
        "belongs nowhere, remove it"
      } else {
        $"belongs in ($expected | str join ', ')"
      }

      $"($group.items.0.word): listed in ($listed | str join ', '); ($belongs)"
    }
  }
  | compact
  | sort
}

def "expected-places" [
  files: list<string>
  configs: table
  comment_free: list<string>
  shared_files: int
]: nothing -> list<string> {
  if ($files | is-empty) {
    return []
  }

  let few = ($files | length) < $shared_files
  if $few and ($files | all {|file| $file not-in $comment_free }) {
    return ($files | each {|file| comment-place $file })
  }

  let nearest = $files | each {|file| nearest-config $file $configs } | uniq
  if ($nearest | length) == 1 {
    $nearest
  } else {
    [(nearest-config "" $configs)]
  }
}

# cspell gives a file the words of its nearest config and of the root one, and
# skips the configs in between.
def "nearest-config" [file: string, configs: table]: nothing -> string {
  let covering = $configs
    | where {|config|
      $config.directory == "" or ($file | str starts-with $"($config.directory)/")
    }

  if ($covering | is-empty) {
    return "cspell.yaml"
  }

  let deepest = $covering
    | each {|config| $config.directory | str length }
    | math max

  $covering
  | where {|config| ($config.directory | str length) == $deepest }
  | first
  | get path
}

def "comment-place" [path: string]: nothing -> string {
  $"a comment in ($path)"
}

def "copy-checkout" [copy: string] {
  let files = list-files --respect-gitignore --glob "*"

  for file in $files {
    let destination = $copy | path join $file
    mkdir ($destination | path dirname)
    open --raw $file | save --raw $destination
  }
}

def "list-files" [
  --glob: string
  --respect-gitignore
]: nothing -> list<string> {
  let ignore = if $respect_gitignore { "--no-require-git" } else { "--no-ignore" }

  (
    ^fd --type file --type symlink --hidden --exclude .git $ignore
      --strip-cwd-prefix --print0 --glob $glob
  )
  | split row (char nul)
  | where {|file| $file != "" and ($file | path expand | path type) == "file" }
  | sort
}

def "find-configs" []: nothing -> table {
  list-files --glob "*"
  | where {|path| ($path | path basename) in $config_names }
  | each {|path|
    let config = open --raw $path | from yaml

    {
      path: $path
      directory: ($path | path dirname)
      words: (
        ($config.words? | default []) ++ ($config.ignoreWords? | default [])
      )
    }
  }
}

def "remove-config-words" [path: string] {
  # cspell stops reporting after a while, and every use has to be seen
  open --raw $path
  | from yaml
  | reject --optional words ignoreWords
  | upsert maxNumberOfProblems 1000000
  | upsert maxDuplicateProblems 1000000
  | to json
  | save --raw --force $path
}

def "find-comments" [configs: list<string>]: nothing -> table {
  let found = ^rg --files-with-matches --hidden --no-ignore -e $directive
    | complete

  $found.stdout
  | lines
  | where {|path| $path not-in $configs }
  | sort
  | each {|path|
    let words = open --raw $path
      | decode utf-8
      | lines
      | parse --regex $"($directive)\(?<rest>.*)"
      | get rest
      | each {|rest|
        $rest | parse --regex '(?<word>\p{L}[\p{L}\p{N}''_]*)' | get word
      }
      | flatten

    { path: $path, words: $words }
  }
}

def "remove-comment-words" [path: string] {
  let content = open --raw $path
    | decode utf-8
    | str replace --all --regex $"($directive).*" ""

  $"($content)\n($sentinel)\n" | save --raw --force $path
}

def "unknown-words" [
  cspell: string
  arguments: list<string>
]: nothing -> table {
  let run = ^$cspell lint . --no-progress --no-summary ...$arguments | complete

  let words = $run.stdout
    | lines
    | parse --regex '^(?<path>.+?):\d+:\d+\s+- \w+ word \((?<word>[^)]+)\)'
    | update word {|usage| $usage.word | str lowercase }

  if $run.exit_code != 0 and ($words | is-empty) {
    error make { msg: $"cspell failed:\n($run.stderr)($run.stdout)" }
  }

  $words
}
