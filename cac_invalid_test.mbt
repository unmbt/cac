///|
test "cac/invalid/unknown option on matched command" {
  let cli = @cac.new()
  cli
  .command("build [entry]", description="Build")
  .option("--foo-bar", "foo bar")
  .option("--aB", "ab")
  |> ignore

  try
    cli.parse(argv=["build", "app.mbt", "--fooBar", "--a-b", "--xx"], run=false)
  catch {
    UnknownOption(flag) => assert_eq(flag, "--xx")
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected UnknownOption")
  }
}

///|
test "cac/invalid/missing required option value" {
  let cli = @cac.new()
  cli
  .command("serve", description="Serve")
  .option("--port <port>", "Server port")
  |> ignore

  try cli.parse(argv=["serve", "--port"], run=false) catch {
    MissingOptionValue(raw) => assert_eq(raw, "--port <port>")
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected MissingOptionValue")
  }
}

///|
test "cac/invalid/missing required positional args and required variadic" {
  let cli = @cac.new()
  cli.command("rm <dir>", description="Remove dir") |> ignore
  cli.command("cook <...food>", description="Cook food") |> ignore

  try cli.parse(argv=["rm"], run=false) catch {
    MissingRequiredArgs(command~, expected~, actual~) => {
      assert_eq(command, "rm <dir>")
      assert_eq(expected, 1)
      assert_eq(actual, 0)
    }
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected MissingRequiredArgs")
  }

  try cli.parse(argv=["cook"], run=false) catch {
    MissingRequiredArgs(expected=1, actual=0, ..) => ()
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected MissingRequiredArgs for required variadic")
  }
}

///|
test "cac/invalid/unused positional args" {
  let cli = @cac.new()
  cli.command("build [entry]", description="Build app") |> ignore

  try cli.parse(argv=["build", "app.mbt", "foo", "bar"], run=false) catch {
    UnusedArgs(args~, ..) => assert_eq(args, ["foo", "bar"])
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected UnusedArgs")
  }
}

///|
test "cac/invalid/dsl required after optional" {
  let cli = @cac.new()
  cli.command("bad [opt] <req>", description="Bad") |> ignore

  try cli.parse(argv=["bad"], run=false) catch {
    InvalidDsl(_) => ()
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected InvalidDsl")
  }
}

///|
test "cac/invalid/dsl variadic not at end and empty brackets" {
  let cli1 = @cac.new()
  cli1.command("bad [...rest] <last>", description="Bad") |> ignore
  try cli1.parse(argv=["bad"], run=false) catch {
    InvalidDsl(_) => ()
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected InvalidDsl")
  }

  let cli2 = @cac.new()
  cli2.command("bad <>", description="Bad") |> ignore
  try cli2.parse(argv=["bad"], run=false) catch {
    InvalidDsl(_) => ()
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected InvalidDsl")
  }
}

///|
test "cac/invalid/dsl invalid option declaration" {
  let cli = @cac.new()
  cli.option("--broken <unclosed", "Broken") |> ignore
  try cli.parse(argv=[], run=false) catch {
    InvalidDsl(_) => ()
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected InvalidDsl")
  }
}

///|
test "cac/invalid/action error is wrapped in ActionError" {
  let cli = @cac.new()
  cli.command("boom", description="Explode").action(_ => fail("kaboom"))
  |> ignore

  try cli.parse(argv=["boom"], run=true) catch {
    ActionError(msg) => assert_true(msg.contains("kaboom"))
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected ActionError")
  }
}

///|
test "cac/invalid/shadowed global option rejects missing value and shadowed short flag" {
  let cli = @cac.new(name="moonset")
  cli.help().version("0.3.0", custom_flags="-V, --version") |> ignore
  cli
  .command("release-notes", description="Notes")
  .option("--version <ver>", "Target version", option_type=String)
  |> ignore

  try cli.parse(argv=["release-notes", "--version"], run=false) catch {
    MissingOptionValue(raw) => assert_eq(raw, "--version <ver>")
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected MissingOptionValue")
  }

  try cli.parse(argv=["release-notes", "-V"], run=false) catch {
    UnknownOption(flag) => assert_eq(flag, "-V")
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected UnknownOption for shadowed -V")
  }
}
