def --wrapped main [...arguments: string] {
  run-external $env.NOUGAT_EXECUTABLE "--checkpoint" $env.NOUGAT_CHECKPOINT ...$arguments
}
