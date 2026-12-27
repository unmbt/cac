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

///|
test "cac/help/direct Command::render_help stays live with shared metadata" {
  let cli = @cac.new(name="live-cli")
  let default_cmd = cli.command("", description="Default entry")
  let build_cmd = cli
    .command("build <entry>", description="Build entry")
    .option("--minify", "Minify output")

  // Configure global options, version, help callback, and another command AFTER creating build_cmd
  cli
  .option("--config <path>", "Config path")
  .help(callback=fn(sections) {
    let out = sections.copy()
    out.push({ title: Some("Notes"), body: "  Acyclic metadata", })
    out
  })
  .version("2.0.0")
  |> ignore
  cli.command("dev", description="Start dev server") |> ignore

  let sub_help = build_cmd.render_help()
  assert_true(sub_help.contains("live-cli/2.0.0"))
  assert_true(sub_help.contains("$ live-cli build <entry>"))
  assert_true(sub_help.contains("--minify"))
  assert_true(sub_help.contains("--config <path>"))
  assert_true(sub_help.contains("-h, --help"))
  assert_true(!sub_help.contains("-v, --version"))
  assert_true(sub_help.contains("Notes:\n  Acyclic metadata"))

  let default_help = default_cmd.render_help()
  assert_true(default_help.contains("build <entry>"))
  assert_true(default_help.contains("dev"))
  assert_true(default_help.contains("-v, --version"))
}

///|
test "cac/help/ephemeral CAC lifecycle has no reference cycle leaks" {
  for i in 0..<64 {
    let cli = @cac.new(name="ephemeral-\{i}")
    let mut ran = false
    cli.option("--verbose", "Verbose logging") |> ignore
    let cmd = cli
      .command("run <target>", description="Run target")
      .option("--count <n>", "Repeat count", default=Json::number(1.0))
      .action(ctx => {
        ignore(ctx.require_arg("target"))
        ran = true
      })
    cli.help().version("0.1.0") |> ignore
    assert_true(cmd.render_help().contains("ephemeral-\{i}/0.1.0"))
    match cli.parse(argv=["run", "app", "--verbose"]) {
      Matched(ctx) => {
        assert_eq(ran, true)
        assert_eq(ctx.bool("verbose"), true)
      }
      _ => fail("Expected Matched outcome")
    }
    assert_true(cli.render_help().contains("run <target>"))
  }
}
