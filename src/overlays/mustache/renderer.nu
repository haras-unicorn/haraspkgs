def "main" [
  --template: string # Path of the template file, or the template itself
  --variables: string # Path of a TOML file, or the TOML itself
  --out: string # File to write; the result goes to stdout when left out
  --chown: string # Owner of the file, as `user:group`
  --chmod: string # Mode of the file, like `600`
] {
  let template_file = if ($template | path exists) {
    $template
  } else {
    let file = (mktemp --tmpdir "mustache-template.XXXXXX")
    $template | save -f $file
    $file
  }

  let rendered = (
    variables-of $variables
    | to json
    | ^mustache --allow-missing-variables=false $template_file
    | complete
  )

  if $template_file != $template {
    rm -f $template_file
  }

  if $rendered.exit_code != 0 {
    error make { msg: $"mustache failed:\n($rendered.stderr)" }
  }

  if $out == null {
    print --no-newline $rendered.stdout
    return
  }

  write-private $rendered.stdout $out --chown $chown --chmod $chmod
}

# The text may hold secrets, so it goes into a new file that only this user can
# read. That file gets its owner and mode and then replaces the output, which
# also works when the mode takes away write permission.
def "write-private" [
  text: string
  out: string
  --chown: string
  --chmod: string
] {
  let directory = $out | path expand --no-symlink | path dirname
  let file = (mktemp --tmpdir-path $directory $".($out | path basename).XXXXXX")

  try {
    $text | save -f $file
    if $chown != null { ^chown $chown $file }
    if $chmod != null { ^chmod $chmod $file }
    mv -f $file $out
  } catch {|error|
    rm -f $file
    error make { msg: $"could not write ($out):\n($error.msg)" }
  }
}

# Reads the variables from a TOML file or text. A string value that is the path
# of a file is replaced by the contents of that file, so a template can use a
# secret that only exists as a file at runtime.
def "variables-of" [variables: string]: nothing -> record {
  let variables = if ($variables | path exists) {
    open --raw $variables | from toml
  } else {
    $variables | from toml
  }

  $variables
  | items { |key, value| [$key (contents-of-file $value)] }
  | into record
}

def "contents-of-file" [value: any]: nothing -> any {
  if ($value | describe) != "string" {
    return $value
  }

  if ($value | path exists) and (($value | path type) == "file") {
    open --raw $value
  } else {
    $value
  }
}
