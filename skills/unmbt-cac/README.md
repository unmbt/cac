# `unmbt-cac` Skill

An agent skill that helps AI coding agents build, maintain, and review MoonBit command-line interfaces using **`unmbt/cac`** and its standalone low-level parser **`unmbt/cac/mri`**.

## What's Included

The `unmbt-cac` skill covers:

- **Module & Package Setup** — `moon add unmbt/cac` and `moon.pkg` imports (zero third-party dependencies, cross-backend Native / Wasm / Wasm-GC / JS)
- **Command Modeling** — Global parsing, subcommands, aliases, and default commands (`""` and `.alias_name("!")`)
- **DSL Syntax & Validation** — `<req>`, `[opt]`, `<...variadic>`, `[...variadic]`, deferred DSL validation via `CacError::InvalidDsl`
- **Option Parsing & Typing** — Boolean flags, `--no-*` negation, `OptionType` (`Auto`, `String`, `Number`, `Bool`, `Array`, `Strings`, `Numbers`), safe number handling, and dot-nested options
- **MoonBit-Native `Json` Ergonomics** — Typed `Context` getters, native `Json` pattern matching, and `#derive(FromJson)` decoding via `ctx.decode()`
- **CLI UX & Pure Execution** — `help()`, custom `HelpSection` callbacks, `version()`, `parse(argv=..., run=false)` for unit tests and `async fn main`, and structured `CacError` handling
- **Standalone `unmbt/cac/mri`** — Low-level argv tokenization and dot-path JSON writing without command routing

## Usage

Once installed, agents use this skill when:

- Building or refactoring a MoonBit CLI with `unmbt/cac`
- Defining commands, aliases, positional args, and options
- Decoding CLI options with `Context` getters, `Json` pattern matching, or `FromJson`
- Integrating CLI parsing with `async fn main` via `parse(run=false)`
- Writing snapshot tests for help/version output or unit tests with explicit `argv`
- Using `unmbt/cac/mri` directly for lightweight flag parsing

### Example Prompts

```text
Build a MoonBit CLI with unmbt/cac that has build and serve subcommands and a --port option
```

```text
Decode unmbt/cac CLI options into a #derive(FromJson) struct with dot-nested --env.* flags
```

```text
Integrate unmbt/cac with async fn main using parse(run=false)
```

```text
Write MoonBit black-box tests for my unmbt/cac CLI including help snapshot tests
```

## Documentation

- [README](../../README.mbt.md)
- [Architecture & Design](../../docs/DESIGN.md)
- [Formal SDD Spec](../../docs/SDD.md)

## License

MIT
