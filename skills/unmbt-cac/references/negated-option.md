# Negated Options

Bare boolean flags like `--open` already accept `--no-open` automatically (`open: false`). Declare an explicit `--no-*` option when you want the negated flag documented in help, defaulted to `true`, or paired with a valued option.

```moonbit
let cli = @cac.new(name="app")

// Defaults `clearScreen` to `true` when omitted
cli.option("--no-clear-screen", "Do not clear the terminal") |> ignore

// Pair a required-value option with an explicit disable flag
cli
  .command("run", description="Run task")
  .option("--config <path>", "Custom config file")
  .option("--no-config", "Disable config file")
  .action(ctx => {
    if ctx.bool("config", default=true) {
      println("config=\{ctx.string("config").unwrap_or("default")}")
    } else {
      println("config disabled")
    }
  })
  |> ignore
```

- `--no-clear-screen` sets default `clearScreen: true` automatically unless you pass an explicit `default=...`.
- When `--config <path>` and `--no-config` are both registered:
  - `--config app.toml` consumes `app.toml` as a string (not treated as boolean).
  - `--no-config` sets `config: false` without raising `MissingOptionValue`.
