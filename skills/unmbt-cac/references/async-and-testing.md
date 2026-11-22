# `async fn main` & Unit Testing with `parse(run=false)`

`unmbt/cac` stays 100% synchronous and zero-dependency. Use `parse(run=false)` to dispatch to `async fn` handlers or write pure unit tests with explicit `argv`.

## Async Dispatch Pattern

```moonbit
async fn main {
  let cli = @cac.new(name="fetcher")
  cli
    .command("get <url>", description="Fetch a URL")
    .option("--timeout <ms>", "Request timeout", default=Json::number(5000.0))
    |> ignore
  cli.help().version("0.1.0") |> ignore

  match cli.parse(run=false) {
    Help(text) | Version(text) => println(text)
    Matched(ctx) =>
      match ctx.command_name {
        "get" => {
          let url = ctx.require_arg("url")
          let timeout = ctx.int("timeout").unwrap_or(5000)
          fetch_url(url, timeout) // your async fn
        }
        _ => ()
      }
  }
}
```

## Pure Unit Testing Pattern

```moonbit
test "explicit argv without side effects" {
  let cli = @cac.new(name="tool")
  cli.command("deploy <env>", description="Deploy") |> ignore

  // Pass user args directly (no "node", "script" prefix)
  match cli.parse(argv=["deploy", "prod"], run=false) {
    Matched(ctx) => assert_eq(ctx.require_arg("env"), "prod")
    _ => fail("Expected Matched")
  }

  // Test expected validation errors using try ... catch ... noraise
  try cli.parse(argv=["deploy"], run=false) catch {
    MissingRequiredArgs(expected=1, actual=0, ..) => ()
    e => fail("Unexpected error: \{e}")
  } noraise {
    _ => fail("Expected MissingRequiredArgs")
  }
}
```

- Stage 3 validation still runs when `run=false` if a command matched.
- If you attach sync `.action(...)` callbacks and call `parse(run=false)`, you can invoke `cli.run_matched_command()` later.
