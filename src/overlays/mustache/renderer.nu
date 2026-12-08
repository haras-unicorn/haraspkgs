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

  # The file gets its owner and mode before the text goes in, because the
  # text may hold secrets, so it is never readable by anyone else
  "" | save -f $out
  if $chown != null { ^chown $chown $out }
  if $chmod != null { ^chmod $chmod $out }
  $rendered.stdout | save -f $out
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
