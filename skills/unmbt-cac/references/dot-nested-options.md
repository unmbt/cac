# Dot-Nested Options & Array Option Types

Use dot-nested flags when passing structured config or indexed lists from the command line, and `OptionType::Array` / `Strings` / `Numbers` when an option should always normalize to an array.

```moonbit
let cli = @cac.new(name="app")
cli
  .command("build", description="Build project")
  .option("--env.* [value]", "Environment variables")
  .option(
    "--externals <ext>",
    "External packages (repeatable)",
    option_type=@cac.OptionType::Strings,
  )
  .action(ctx => {
    let port = ctx.int("env.PORT")              // reads nested options["env"]["PORT"]
    let externals = ctx.strings("externals")    // always Array[String]
    println("port=\{port} externals=\{externals.join(", ")}")
  })
  |> ignore
```

- `--env.* [value]` strips `.*` when registering the option root (`env`) while documenting dot-nested usage in help.
- `--env.NODE_ENV=prod --env.PORT=3000` produces `{ "env": { "NODE_ENV": "prod", "PORT": "3000" } }`.
- Numeric path segments (`--list.0 a --list.1 b`) construct a `Json::Array` (`["a", "b"]`).
- Conflicting scalar vs nested writes (e.g. `--a=1 --a.b=2`) raise `CacError::DotPathConflict`.
- Array option types (`Array`, `Strings`, `Numbers`) are **omitted** from `ctx.options` when the user does not pass the flag; when passed once (`--externals foo`), they wrap into `["foo"]`.
