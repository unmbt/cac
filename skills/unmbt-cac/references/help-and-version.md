# Help, Version, and Snapshot Testing

`unmbt/cac` separates pure rendering (`render_help()` / `render_version()`) from printing (`output_help()` / `output_version()`), making help output deterministic across all backends and trivial to snapshot test.

```moonbit
test "help and version snapshots" {
  let cli = @cac.new(name="my-cli")
  cli
    .option("--type [type]", "Choose a project type", default=Json::string("node"))
    .command("lint [...files]", description="Lint files")
    .option("--fix", "Auto fix issues")
    .example_fn(fn(bin) { "  $ \{bin} lint src --fix" })
    |> ignore

  cli
    .help(callback=fn(sections) {
      let out = sections.copy()
      out.push({ title: Some("License"), body: "  MIT" })
      out
    })
    .version("0.1.0")
    |> ignore

  match cli.parse(argv=["lint", "--help"], run=false) {
    Help(text) => assert_true(text.contains("License:\n  MIT"))
    _ => fail("Expected Help")
  }

  match cli.parse(argv=["-v"], run=false) {
    Version(text) => assert_eq(text, "my-cli/0.1.0")
    _ => fail("Expected Version")
  }
}
```

- `help()` registers `-h, --help`; `version("0.1.0")` registers `-v, --version` (overridable via `custom_flags="-V, --version"`).
- Named subcommand help automatically hides `--version`; global and default command help keep it.
- With `run=true`, `parse()` prints help/version and still returns `Help(text)` / `Version(text)`. With `run=false`, nothing is printed.
- `render_version()` returns deterministic `"{name}/{version}"` on Native, Wasm, and JS.
