---
name: unmbt-cac
description: Build and maintain MoonBit command-line interfaces with `unmbt/cac` and `unmbt/cac/mri`. Use when a task involves the `unmbt/cac` MoonBit module, authoring or reviewing MoonBit CLI apps, defining commands/options/positional args with cac DSL, generating help or version output, decoding CLI options via `Context` getters / `Json` pattern matching / `FromJson`, integrating with `async fn main` via `parse(run=false)`, handling `CacError`, or using `unmbt/cac/mri` standalone.
---

# `unmbt/cac` (MoonBit CLI Framework)

Use `unmbt/cac` to build zero-dependency, cross-backend (Native / Wasm / Wasm-GC / JS) MoonBit CLIs with a compact chainable DSL:

```moonbit
fn main {
  let cli = @cac.new(name="my-cli")
  cli.option("--config <path>", "Path to config file") |> ignore

  cli
    .command("rm <dir> [...otherDirs]", description="Remove directories")
    .alias_name("remove")
    .option("-r, --recursive", "Remove recursively")
    .option("--force", "Force removal", default=Json::boolean(false))
    .action(ctx => {
      let dir = ctx.require_arg("dir")
      let others = ctx.rest()
      let recursive = ctx.bool("recursive")
      println("rm \{dir} others=\{others.join(", ")} r=\{recursive}")
    })
    |> ignore

  try cli.help().version("0.1.0").parse() catch {
    err => println("Error: \{err}")
  } noraise {
    _ => ()
  }
}
```

Install with `moon add unmbt/cac` and import in `moon.pkg`:

```text
import {
  "unmbt/cac",
}
```

Add `"moonbitlang/core/json"` to `moon.pkg` as well whenever you use `#derive(FromJson)` with `ctx.decode()`.

## Build MoonBit CLIs This Way

1. **Choose the command shape first.**
   - Use global parsing (no `.command(...)`) only for tiny CLIs.
   - Use `cli.command("verb ...", description="...")` for subcommand CLIs.
   - Use a default command (`""` or `.alias_name("!")`) when the primary action should run without an explicit verb.
2. **Model positional arguments before options.**
   - `<arg>` is required; `[arg]` is optional.
   - `<...rest>` is required variadic (at least 1 arg); `[...rest]` is optional variadic (0 or more).
   - Required args cannot follow optional args, variadic args must be last, and arg names must be unique.
3. **Keep builder chains fluent; handle errors at `parse()`.**
   - `.command(...)` and `.option(...)` are non-raising builders; invalid DSLs are recorded and raised at `parse()` as `CacError::InvalidDsl`.
   - Use `|> ignore` to terminate configuration chains.
   - Use arrow lambdas (`ctx => { ... }`) in `.action(...)` so MoonBit infers `raise` cleanly without deprecated-syntax warnings.
4. **Read options safely through `Context` or `Json`.**
   - Default `coerce_numbers` is `false` so strings like `"00123"` and `"1.0"` never lose leading zeros or formatting.
   - Use `ctx.int("port")` / `ctx.double("rate")` to parse both `Json::Number` and numeric `Json::String`.
   - Use `option_type=Number` (or `Strings` / `Numbers` / `Array`) when you want `ctx.options` typed upfront for `Json` pattern matching or `ctx.decode()`.
5. **Isolate side effects for tests and `async fn main`.**
   - Pass explicit `argv=["build", "--minify"]` directly (do **not** prepend `"node", "bin"`).
   - Omitting `argv` reads `@env.args()` automatically with backend-aware slicing (`#cfg(target="js")` skips 2 items; Native/Wasm skips 1).
   - Use `parse(run=false)` in tests and `async fn main` — it performs zero stdout printing and returns `ParseOutcome::Help(String) | Version(String) | Matched(Context)`.

## DSL Syntax & Parsing Rules

| Need | `unmbt/cac` form | Result |
| --- | --- | --- |
| Required arg | `rm <dir>` | `ctx.require_arg("dir")` / `ctx.arg("dir")` |
| Optional arg | `deploy [path]` | `ctx.arg("path")` returns `String?` |
| Variadic arg (0+) | `rm <dir> [...otherDirs]` | `ctx.rest()` returns `Array[String]` |
| Variadic arg (1+) | `cook <...food>` | `ctx.rest()` (raises `MissingRequiredArgs` if empty) |
| Boolean flag | `-r, --recursive` | accepts `--recursive`, `-r`, and `--no-recursive` |
| Optional option value | `--scale [level]` | string value or `true` |
| Required option value | `--out <dir>` | missing value raises `MissingOptionValue` |
| Explicit negated option | `--no-clear-screen` | defaults `clearScreen` to `true` |
| Repeated option | `--tag a --tag b` | `ctx.strings("tag")` → `["a", "b"]` |
| Force array option | `option_type=Array` / `Strings` | omitted stays absent; single value becomes `[v]` |
| Dot-nested option | `--env.PORT=3000` / `--env.* [v]` | `ctx.get("env.PORT")` or `ctx.options` nested object |
| Passthrough args | `-- moon test` | `ctx.raw_rest` and `ctx.options["--"]` |

Key parsing invariants:
- **camelCase**: Only the segment before the first `.` is camelCased (`--clear-screen` → `clearScreen`, `--my-env.API_KEY` → `myEnv.API_KEY`).
- **Stage 1 pre-matching**: Each command's options are used when resolving the command token, so `build -p` (boolean) and `serve -p <port>` (valued) coexist cleanly.
- **Negated + valued pair**: Declaring both `--config <path>` and `--no-config` allows `--no-config` (`config: false`) without triggering `MissingOptionValue`, while `--config app.toml` still consumes `app.toml`.
- **Stage 3 validation**: Whenever a subcommand or default command is matched (even with `run=false`), `unmbt/cac` validates unknown options (unless `allow_unknown_options()`), missing required option values, missing required args, and unused extra args. Global-only mode (no matched command) stays permissive.
- **No `exit()`**: Library code never terminates the process; all failures raise `CacError`.

## Scenario References

Read the reference that matches the task:

| Scenario | Reference |
| --- | --- |
| Global options and free-form positional args | [basic-usage](references/basic-usage.md) |
| Multiple subcommands, aliases, variadic args, and actions | [sub-commands](references/sub-commands.md) |
| Default commands (`""` and `.alias_name("!")`) | [default-command](references/default-command.md) |
| Explicit `--no-*` negated options & pairing with `<val>` | [negated-option](references/negated-option.md) |
| Dot-nested objects, array indices, and `OptionType::Array` | [dot-nested-options](references/dot-nested-options.md) |
| Native `Json` pattern matching & `#derive(FromJson)` decode | [json-match-and-decode](references/json-match-and-decode.md) |
| Help, version, custom `HelpSection` callback, and snapshots | [help-and-version](references/help-and-version.md) |
| `parse(run=false)` for `async fn main` and unit testing | [async-and-testing](references/async-and-testing.md) |
| Standalone low-level argv parsing with `unmbt/cac/mri` | [mri-standalone](references/mri-standalone.md) |

## Error Handling (`CacError`)

```moonbit
try cli.parse(argv=args, run=true) catch {
  InvalidDsl(msg) => println("CLI definition bug: \{msg}")
  UnknownOption(flag) => println("Unknown option: \{flag}")
  MissingOptionValue(raw) => println("Missing value for \{raw}")
  MissingRequiredArgs(command~, expected~, actual~) =>
    println("`\{command}` requires \{expected} arg(s), got \{actual}")
  UnusedArgs(command~, args~) =>
    println("Unexpected extra args for `\{command}`: \{args.join(", ")}")
  DotPathConflict(path) => println("Conflicting option path: \{path}")
  ActionError(msg) => println("Command failed: \{msg}")
} noraise {
  Help(_) | Version(_) | Matched(_) => ()
}
```

## Public API Surface

### `CAC` (`@cac.new`)

```moonbit
@cac.new(name? : String, coerce_numbers? : Bool) -> CAC
CAC::name(self) -> String
CAC::usage(self, text : String) -> CAC
CAC::command(self, raw_name : String, description? : String, allow_unknown_options? : Bool, ignore_option_default_value? : Bool) -> Command
CAC::option(self, raw_name : String, description : String, default? : Json, option_type? : OptionType) -> CAC
CAC::help(self, callback? : (Array[HelpSection]) -> Array[HelpSection]) -> CAC
CAC::version(self, version : String, custom_flags? : String) -> CAC
CAC::example(self, text : String) -> CAC
CAC::example_fn(self, f : (String) -> String) -> CAC
CAC::parse(self, argv? : Array[String], run? : Bool) -> ParseOutcome raise CacError
CAC::run_matched_command(self) -> Unit raise CacError
CAC::render_help(self) -> String
CAC::render_version(self) -> String
CAC::output_help(self) -> Unit
CAC::output_version(self) -> Unit
CAC::matched_command_name(self) -> String?
CAC::raw_args(self) -> Array[String]
```

### `Command`

```moonbit
Command::usage(self, text : String) -> Command
Command::allow_unknown_options(self) -> Command
Command::ignore_option_default_value(self) -> Command
Command::option(self, raw_name : String, description : String, default? : Json, option_type? : OptionType) -> Command
Command::alias_name(self, name : String) -> Command
Command::example(self, text : String) -> Command
Command::example_fn(self, f : (String) -> String) -> Command
Command::action(self, callback : (Context) -> Unit raise) -> Command
Command::render_help(self) -> String
```

### `Context` & `OptionType`

```moonbit
Context::arg(self, name : String) -> String?
Context::require_arg(self, name : String) -> String raise CacError
Context::rest(self) -> Array[String]
Context::has(self, key : String) -> Bool
Context::get(self, key : String) -> Json?
Context::bool(self, key : String, default? : Bool) -> Bool
Context::string(self, key : String) -> String?
Context::int(self, key : String) -> Int?
Context::double(self, key : String) -> Double?
Context::strings(self, key : String) -> Array[String]
Context::decode[T : @json.FromJson](self) -> T raise @json.JsonDecodeError

enum OptionType { Auto; String; Number; Bool; Array; Strings; Numbers }
```
