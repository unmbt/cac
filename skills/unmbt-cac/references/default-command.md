# Default Commands

A default command runs when no named subcommand matches. There are two equivalent ways to define one:

## 1. Empty command name `""` (or bare positional args like `"[...files]"`)

```moonbit
let cli = @cac.new(name="app")
cli
  .command("", description="Do something")
  .alias_name("something")
  .action(_ => println("Did something!"))
  |> ignore
```

## 2. Named command marked with `.alias_name("!")`

```moonbit
let cli = @cac.new(name="app")
cli
  .command("something", description="Do something")
  .alias_name("!")
  .action(_ => println("Did something!"))
  |> ignore
```

- Both forms match empty argv `[]` as well as `["something"]`.
- A default command with positional args (e.g., `cli.command("[...files]", description="Run files")`) captures all positional tokens when no other subcommand matches.
- Default commands still appear in global `--help` output and still display `--version`.
