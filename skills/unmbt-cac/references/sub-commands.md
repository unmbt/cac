# Subcommands & Variadic Arguments

Use this pattern for multi-command CLIs with aliases, required/optional/variadic positional arguments, command-scoped options, and action callbacks.

```moonbit
fn main {
  let cli = @cac.new(name="my-cli")
  cli.option("--config <path>", "Path to config file") |> ignore

  cli
    .command("rm <dir> [...otherDirs]", description="Remove directories")
    .alias_name("remove")
    .option("-r, --recursive", "Remove recursively")
    .option("--force", "Force removal", default=Json::boolean(false))
    .example_fn(fn(bin) { "  $ \{bin} rm ./dist -r" })
    .action(ctx => {
      let dir = ctx.require_arg("dir")
      let others = ctx.rest()
      let recursive = ctx.bool("recursive")
      println("rm dir=\{dir} others=\{others.join(", ")} recursive=\{recursive}")
    })
    |> ignore

  cli
    .command("cook <...food>", description="Require at least one item")
    .action(ctx => println("cooking: \{ctx.rest().join(", ")}"))
    |> ignore

  try cli.help().version("0.1.0").parse() catch {
    err => println("Error: \{err}")
  } noraise {
    _ => ()
  }
}
```

- Use `.alias_name("...")` (not `.alias`, which is a MoonBit keyword).
- `<...food>` requires at least 1 argument (`MissingRequiredArgs` otherwise); `[...otherDirs]` accepts 0 or more.
- Different subcommands may reuse the same short flag with different types (e.g., `build -p` as boolean vs `serve -p <port>` as valued).
- Use `.allow_unknown_options()` only when forwarding flags to another tool, and `.ignore_option_default_value()` when defaults should show in help without populating `ctx.options`.
