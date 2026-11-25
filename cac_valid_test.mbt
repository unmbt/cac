///|
test "cac/valid/basic global usage without commands" {
  let cli = @cac.new(name="my-cli")
  cli.option("--type <type>", "Choose a project type") |> ignore
  match cli.parse(argv=["foo", "bar", "--type", "ok", "command"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.command_name, "")
      assert_eq(ctx.args, ["foo", "bar", "command"])
      assert_eq(ctx.string("type"), Some("ok"))
      json_inspect(ctx.options, content={ "--": [], "type": "ok" })
    }
    _ => fail("Expected Matched outcome")
  }
}

///|
test "cac/valid/subcommand with required, variadic args, alias, and action" {
  let cli = @cac.new(name="my-cli")
  let mut captured_dir = ""
  let mut captured_rest : Array[String] = []
  let mut captured_recursive = false

  cli
  .command("rm <dir> [...otherDirs]", description="Remove a directory")
  .alias_name("remove")
  .option("-r, --recursive", "Remove recursively")
  .option("--force", "Force removal", default=Json::boolean(false))
  .action(ctx => {
    captured_dir = ctx.require_arg("dir")
    captured_rest = ctx.rest()
    captured_recursive = ctx.bool("recursive")
  })
  |> ignore

  match cli.parse(argv=["remove", "./dist", "a", "b", "-r"]) {
    Matched(ctx) => {
      assert_eq(ctx.command_name, "remove")
      assert_eq(cli.matched_command_name(), Some("remove"))
      assert_eq(captured_dir, "./dist")
      assert_eq(captured_rest, ["a", "b"])
      assert_eq(captured_recursive, true)
      assert_eq(ctx.bool("force"), false)
    }
    _ => fail("Expected Matched outcome")
  }
}

///|
test "cac/valid/stage1 resolves command-specific option types with same flag" {
  let cli = @cac.new(name="tool")
  cli
  .command("build [entry]", description="Build app")
  .option("-p, --prod", "Production mode")
  |> ignore
  cli
  .command("serve", description="Start dev server")
  .option("-p, --port <port>", "Server port")
  |> ignore

  // In `build`, `-p` is boolean so `app.mbt` is positional arg `entry`
  match cli.parse(argv=["-p", "build", "app.mbt"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.command_name, "build")
      assert_eq(ctx.arg("entry"), Some("app.mbt"))
      assert_eq(ctx.bool("prod"), true)
    }
    _ => fail("Expected Matched build")
  }

  // In `serve`, `-p` takes a value so `8080` is port, not command name
  match cli.parse(argv=["-p", "8080", "serve"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.command_name, "serve")
      assert_eq(ctx.int("port"), Some(8080))
    }
    _ => fail("Expected Matched serve")
  }
}

///|
test "cac/valid/default command empty name and inverted alias bang" {
  let cli1 = @cac.new(name="app")
  let mut ran1 = 0
  cli1
  .command("", description="Do something")
  .alias_name("something")
  .action(fn(_) { ran1 += 1 })
  |> ignore
  ignore(cli1.parse(argv=[]))
  ignore(cli1.parse(argv=["something"]))
  assert_eq(ran1, 2)

  let cli2 = @cac.new(name="app")
  let mut ran2 = 0
  cli2
  .command("something", description="Do something")
  .alias_name("!")
  .action(fn(_) { ran2 += 1 })
  |> ignore
  ignore(cli2.parse(argv=[]))
  ignore(cli2.parse(argv=["something"]))
  assert_eq(ran2, 2)
}

///|
test "cac/valid/negated options default true and coexist with valued option" {
  let cli = @cac.new()
  cli
  .option("--foo [foo]", "Set foo")
  .option("--no-foo", "Disable foo")
  .option("--bar [bar]", "Set bar")
  .option("--no-bar", "Disable bar")
  .option("--no-clear-screen", "No clear screen")
  |> ignore

  match cli.parse(argv=["--foo", "hello", "--bar"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.string("foo"), Some("hello"))
      assert_eq(ctx.bool("bar"), true)
      assert_eq(ctx.bool("clearScreen"), true)
    }
    _ => fail("Expected Matched")
  }

  // `--config <config>` + `--no-config` allows `--no-config` without missing-value error
  let cli2 = @cac.new()
  cli2
  .command("run", description="Run")
  .option("--config <config>", "Config file")
  .option("--no-config", "Disable config file")
  |> ignore
  match cli2.parse(argv=["run", "--no-config"], run=false) {
    Matched(ctx) => assert_eq(ctx.bool("config", default=true), false)
    _ => fail("Expected Matched")
  }
}

///|
test "cac/valid/double dashes passthrough" {
  let cli = @cac.new()
  match cli.parse(argv=["foo", "bar", "--", "npm", "test"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.args, ["foo", "bar"])
      assert_eq(ctx.raw_rest, ["npm", "test"])
      json_inspect(ctx.options, content={ "--": ["npm", "test"] })
    }
    _ => fail("Expected Matched")
  }
}

///|
test "cac/valid/dot nested options and array option types" {
  let cli = @cac.new()
  cli
  .option("--type <type>", "Choose type", default=Json::string("node"))
  .option("--externals <ext>", "Externals", option_type=Array)
  .option("--scale [level]", "Scaling level")
  |> ignore

  // Omitted array option must not materialize in options
  match cli.parse(argv=["--type", "node"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.has("externals"), false)
      assert_eq(ctx.string("type"), Some("node"))
    }
    _ => fail("Expected Matched")
  }

  match
    cli.parse(argv=["--externals.env.prod", "production", "--scale"], run=false) {
    Matched(ctx) => {
      json_inspect(ctx.get("externals").unwrap(), content=[
        { "env": { "prod": "production" } },
      ])
      assert_eq(ctx.bool("scale"), true)
    }
    _ => fail("Expected Matched")
  }

  match
    cli.parse(argv=["--externals", "foo", "--externals", "bar"], run=false) {
    Matched(ctx) => assert_eq(ctx.strings("externals"), ["foo", "bar"])
    _ => fail("Expected Matched")
  }
}

///|
test "cac/valid/ignore_option_default_value and allow_unknown_options" {
  let cli = @cac.new()
  cli
  .command("build", description="Build project")
  .ignore_option_default_value()
  .allow_unknown_options()
  .option("--type [type]", "Project type", default=Json::string("node"))
  |> ignore

  match cli.parse(argv=["build", "--extra", "123"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.has("type"), false)
      assert_eq(ctx.string("extra"), Some("123"))
    }
    _ => fail("Expected Matched")
  }
}

///|
#derive(Eq, Debug, FromJson)
struct ServerConfig {
  host : String
  port : Int32
  debug : Bool
}

///|
test "cac/valid/json pattern matching and FromJson decode" {
  let cli = @cac.new(name="srv")
  cli
  .command("start", description="Start server")
  .option("--host <host>", "Host", default=Json::string("127.0.0.1"))
  .option(
    "--port <port>",
    "Port",
    default=Json::number(8080.0),
    option_type=Number,
  )
  .option("--debug", "Debug mode", default=Json::boolean(false))
  |> ignore

  match cli.parse(argv=["start", "--port", "3000", "--debug"], run=false) {
    Matched(ctx) => {
      match ctx.options {
        { "host": String(h), "port": Number(p, ..), "debug": True, .. } => {
          assert_eq(h, "127.0.0.1")
          assert_eq(p, 3000.0)
        }
        _ => fail("Json pattern match failed")
      }
      let cfg : ServerConfig = ctx.decode()
      assert_eq(cfg, { host: "127.0.0.1", port: 3000, debug: true, })
    }
    _ => fail("Expected Matched")
  }
}

///|
test "cac/valid/run_matched_command after parse run=false" {
  let cli = @cac.new(name="demo")
  let mut called = false
  cli.command("ping", description="Ping").action(fn(_) { called = true })
  |> ignore

  ignore(cli.parse(argv=["ping"], run=false))
  assert_eq(called, false)
  cli.run_matched_command()
  assert_eq(called, true)
}

///|
test "cac/valid/kebab-case booleans, negate=false, option shadowing, and bare dash" {
  let cli = @cac.new(name="moonset")
  cli
  .option("--format <fmt>", "Format", option_type=String)
  .help()
  .version("0.3.0", custom_flags="-V, --version")
  |> ignore

  cli.command("version", description="Bump").option("--dry-run", "Dry run")
  |> ignore
  cli
  .command("pre [action] [tag]", description="Prerelease")
  .option("--initial-version", "Initial version")
  |> ignore
  cli
  .command("publish", description="Publish")
  .option("--tag <dist-tag>", "Dist tag", option_type=String)
  .option("--no-tag", "Skip git tag", negate=false)
  |> ignore
  cli
  .command("publish-plan", description="Plan")
  .option("--output <path>", "Output path", option_type=String)
  |> ignore
  cli
  .command("release-notes", description="Notes")
  .option("--version <ver>", "Target version", option_type=String)
  |> ignore

  // Kebab-case boolean before subcommand and before positional arg
  match cli.parse(argv=["--dry-run", "version"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.command_name, "version")
      assert_eq(ctx.bool("dryRun"), true)
    }
    _ => fail("Expected version Matched")
  }
  match
    cli.parse(argv=["pre", "--initial-version", "enter", "alpha"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.command_name, "pre")
      assert_eq(ctx.arg("action"), Some("enter"))
      assert_eq(ctx.arg("tag"), Some("alpha"))
      assert_eq(ctx.bool("initialVersion"), true)
    }
    _ => fail("Expected pre Matched")
  }

  // Literal `--no-tag` (`negate=false`) coexists with `--tag <dist-tag>` in both orders
  match cli.parse(argv=["publish", "--tag", "next", "--no-tag"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.string("tag"), Some("next"))
      assert_eq(ctx.bool("noTag"), true)
    }
    _ => fail("Expected publish Matched")
  }
  match cli.parse(argv=["publish", "--no-tag", "--tag", "next"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.string("tag"), Some("next"))
      assert_eq(ctx.bool("noTag"), true)
    }
    _ => fail("Expected publish Matched (reordered)")
  }

  // Subcommand `--version <ver>` overrides global `-V, --version`
  match cli.parse(argv=["release-notes", "--version", "0.1.0"], run=false) {
    Matched(ctx) => {
      assert_eq(ctx.command_name, "release-notes")
      assert_eq(ctx.string("version"), Some("0.1.0"))
    }
    _ => fail("Expected release-notes Matched")
  }
  match cli.parse(argv=["-V"], run=false) {
    Version(text) => assert_eq(text, "moonset/0.3.0")
    _ => fail("Expected global -V Version")
  }
  match cli.parse(argv=["--version"], run=false) {
    Version(text) => assert_eq(text, "moonset/0.3.0")
    _ => fail("Expected global --version Version")
  }

  // Bare `-` accepted as option value
  match cli.parse(argv=["publish-plan", "--output", "-"], run=false) {
    Matched(ctx) => assert_eq(ctx.string("output"), Some("-"))
    _ => fail("Expected publish-plan Matched")
  }
}
