# `unmbt/cac`

A simple, declarative, chainable CLI parser for MoonBit — inspired by [cac](https://github.com/cacjs/cac) and [mri](https://github.com/lukeed/mri).

- **Zero third-party dependencies** — depends only on `moonbitlang/core`.
- **Cross-backend** — works on Native, Wasm, Wasm-GC, and JavaScript.
- **Two-layer architecture** — includes a standalone low-level parser package `unmbt/cac/mri`.
- **MoonBit-native `Json` options** — supports native `Json` pattern matching, dot-nested objects (`--env.PORT=3000`), `derive(FromJson)` decoding, and typed `Context` getters.
- **Pure & side-effect-isolated** — never calls `exit()`; raises structured `CacError`; supports `parse(argv=..., run=false)` for unit testing and `async fn main`.

## Quick Start

```mbt check
///|
test "quick start subcommand" {
  let cli = @cac.new(name="my-cli")
  cli.option("--config <path>", "Path to config file") |> ignore

  let mut summary = ""
  cli
  .command("rm <dir> [...otherDirs]", description="Remove a directory")
  .alias_name("remove")
  .option("-r, --recursive", "Remove recursively")
  .option("--force", "Force removal", default=Json::boolean(false))
  .action(ctx => {
    let dir = ctx.require_arg("dir")
    let others = ctx.rest()
    let recursive = ctx.bool("recursive")
    summary = "\{dir}|\{others.join(",")}|r=\{recursive}"
  })
  |> ignore

  ignore(cli.help().version("0.1.0").parse(argv=["rm", "./dist", "tmp", "-r"]))
  assert_eq(summary, "./dist|tmp|r=true")
}
```

## Native `Json` Pattern Matching & `FromJson`

```mbt check
///|
#derive(Eq, Debug, FromJson)
struct BuildOpts {
  minify : Bool
  target : String
}

///|
test "json pattern matching and decode" {
  let cli = @cac.new(name="bundler")
  cli
  .command("build", description="Build project")
  .option("--no-minify", "Disable minification")
  .option("--target <t>", "Build target", default=Json::string("wasm"))
  |> ignore

  match cli.parse(argv=["build", "--target", "native"], run=false) {
    @cac.ParseOutcome::Matched(ctx) => {
      match ctx.options {
        { "minify": True, "target": String(t), .. } => assert_eq(t, "native")
        _ => fail("unexpected options")
      }
      let opts : BuildOpts = ctx.decode()
      assert_eq(opts, { minify: true, target: "native", })
    }
    _ => fail("expected Matched")
  }
}
```

## Using with `async fn main`

Because `unmbt/cac` is 100% synchronous and zero-dependency, async CLIs can use `parse(run=false)` and dispatch directly:

```mbt nocheck
///|
async fn main {
  let cli = @cac.new(name="fetcher")
  cli.command("get <url>", description="Fetch a URL") |> ignore
  cli.help().version("0.1.0") |> ignore

  match cli.parse(run=false) {
    @cac.ParseOutcome::Help(text) | @cac.ParseOutcome::Version(text) =>
      println(text)
    @cac.ParseOutcome::Matched(ctx) =>
      match ctx.command_name {
        "get" => fetch_url(ctx.require_arg("url")) // your async fn
        _ => ()
      }
  }
}
```

## Standalone `unmbt/cac/mri`

If you only need low-level argv tokenization, short-flag grouping, `--no-*` negation, `--` passthrough, and dot-nested JSON paths, import `"unmbt/cac/mri"` directly.

## Documentation

- Architecture & design rationale: [docs/DESIGN.md](docs/DESIGN.md)
- Formal SDD specification & error matrix: [docs/SDD.md](docs/SDD.md)
- Runnable examples: [examples/basic](examples/basic), [examples/subcommands](examples/subcommands), [examples/json_match](examples/json_match)
