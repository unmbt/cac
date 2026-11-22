# Basic Usage

Use this pattern when the CLI only needs free-form positional args plus global options without defining subcommands.

```moonbit
fn main {
  let cli = @cac.new(name="basic-cli")
  cli
    .option("--type <type>", "Choose a project type", default=Json::string("node"))
    .option("-v, --verbose", "Enable verbose logs")
    .help()
    .version("0.1.0")
    |> ignore

  try cli.parse() catch {
    err => println("Error: \{err}")
  } noraise {
    Help(_) | Version(_) => ()
    Matched(ctx) => {
      println("args=\{ctx.args.join(", ")}")
      println("type=\{ctx.string("type").unwrap_or("none")}")
      println("verbose=\{ctx.bool("verbose")}")
    }
  }
}
```

- `cli.option(...)` registers global options.
- Even with no `.command(...)` registered, `cli.parse()` returns `ParseOutcome::Matched(ctx)` with `ctx.command_name == ""`, `ctx.args`, `ctx.raw_rest`, and `ctx.options`.
- Global-only mode is permissive and does not reject undeclared options.
