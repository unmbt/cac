///|
test "cac/help/global and subcommand help and version" {
  let cli = @cac.new(name="my-cli")
  cli
  .option(
    "--type [type]",
    "Choose a project type",
    default=Json::string("node"),
  )
  .option("--name <name>", "Provide your name")
  |> ignore
  cli
  .command("lint [...files]", description="Lint files")
  .option("--fix", "Auto fix issues")
  .example_fn(fn(bin) { "  $ \{bin} lint src --fix" })
  |> ignore
  cli.command("[...files]", description="Run files") |> ignore
  cli.help().version("0.1.0") |> ignore

  // Global help snapshot (includes --version)
  match cli.parse(argv=["--help"], run=false) {
    Help(text) =>
      inspect(
        text,
        content=(
          #|my-cli/0.1.0
          #|
          #|Usage:
          #|  $ my-cli [...files]
          #|
          #|Commands:
          #|  lint [...files]  Lint files
          #|  [...files]       Run files
          #|
          #|For more info, run any command with the `--help` flag:
          #|  $ my-cli lint --help
          #|  $ my-cli --help
          #|
          #|Options:
          #|  --type [type]  Choose a project type (default: node)
          #|  --name <name>  Provide your name
          #|  -h, --help     Display this message
          #|  -v, --version  Display version number
        ),
      )
    _ => fail("Expected Help outcome")
  }

  // Subcommand help snapshot (excludes --version, includes command options & examples)
  match cli.parse(argv=["lint", "--help"], run=false) {
    Help(text) =>
      inspect(
        text,
        content=(
          #|my-cli/0.1.0
          #|
          #|Usage:
          #|  $ my-cli lint [...files]
          #|
          #|Options:
          #|  --fix          Auto fix issues
          #|  --type [type]  Choose a project type (default: node)
          #|  --name <name>  Provide your name
          #|  -h, --help     Display this message
          #|
          #|Examples:
          #|  $ my-cli lint src --fix
        ),
      )
    _ => fail("Expected subcommand Help outcome")
  }

  // `--help` before subcommand preserves `matched_command_name()` and renders subcommand help
  match cli.parse(argv=["--help", "lint"], run=false) {
    Help(text) => {
      assert_eq(cli.matched_command_name(), Some("lint"))
      assert_true(text.contains("$ my-cli lint [...files]"))
      assert_true(text.contains("--fix"))
    }
    _ => fail("Expected subcommand Help outcome for `--help lint`")
  }

  // Version flag returns Version outcome
  match cli.parse(argv=["-v"], run=false) {
    Version(text) => assert_eq(text, "my-cli/0.1.0")
    _ => fail("Expected Version outcome")
  }
}

///|
test "cac/help/custom help section callback" {
  let cli = @cac.new(name="tool")
  cli.help(callback=fn(sections) {
    let out = sections.copy()
    out.push({ title: Some("License"), body: "  MIT", })
    out
  })
  |> ignore

  match cli.parse(argv=["-h"], run=false) {
    Help(text) => assert_true(text.contains("License:\n  MIT"))
    _ => fail("Expected Help outcome")
  }
}

///|
test "cac/help/subcommand local --version option is shown while global -V is hidden" {
  let cli = @cac.new(name="moonset")
  cli.help().version("0.3.0", custom_flags="-V, --version") |> ignore
  cli
  .command("release-notes", description="Extract notes")
  .option("--version <ver>", "Target version")
  |> ignore

  match cli.parse(argv=["release-notes", "--help"], run=false) {
    Help(text) => {
      assert_eq(cli.matched_command_name(), Some("release-notes"))
      assert_true(text.contains("--version <ver>"))
      assert_true(!text.contains("-V, --version"))
    }
    _ => fail("Expected Help outcome")
  }
}
