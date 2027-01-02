# cspell:ignore nltk
def --wrapped main [...arguments: string] {
  $env.NLTK_DATA = (nltk-data)
  run-external $env.NOUGAT_EXECUTABLE "--checkpoint" $env.NOUGAT_CHECKPOINT ...$arguments
}

def nltk-data []: nothing -> string {
  if "NLTK_DATA" in $env {
    return $env.NLTK_DATA
  }

  let cache = ($env.XDG_CACHE_HOME? | default ($env.HOME | path join ".cache"))
  let directory = ($cache | path join "nougat" "nltk_data")
  mkdir $directory
  $directory
}
