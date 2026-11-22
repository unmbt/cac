# Native `Json` Pattern Matching & `FromJson` Decode

Because `ctx.options` is a MoonBit `Json`, you can pattern match directly or deserialize into a strongly-typed struct using `#derive(FromJson)` and `ctx.decode()`.

`moon.pkg`:
```text
import {
  "moonbitlang/core/json",
  "unmbt/cac",
}
```

`main.mbt`:
```moonbit
#derive(Debug, FromJson)
struct ServeConfig {
  host : String
  port : Int
  debug : Bool
}

fn main {
  let cli = @cac.new(name="srv")
  cli
    .command("serve", description="Start HTTP server")
    .option("--host <host>", "Bind address", default=Json::string("127.0.0.1"))
    .option(
      "--port <port>",
      "Listen port",
      default=Json::number(3000.0),
      option_type=@cac.OptionType::Number,
    )
    .option("--debug", "Enable debug mode", default=Json::boolean(false))
    .action(ctx => {
      // 1. Native MoonBit Json pattern matching
      match ctx.options {
        { "host": String(host), "port": Number(port, ..), .. } =>
          println("Pattern matched: \{host}:\{port}")
        _ => ()
      }
      // 2. Strongly-typed FromJson decoding
      let cfg : ServeConfig = ctx.decode()
      println("Decoded: \{cfg.host}:\{cfg.port} debug=\{cfg.debug}")
    })
    |> ignore

  try cli.help().version("0.1.0").parse() catch {
    err => println("Error: \{err}")
  } noraise {
    _ => ()
  }
}
```

- Set `option_type=Number` on numeric options when decoding into `Int` / `Double` fields via `FromJson`, since `coerce_numbers` defaults to `false`.
- Always provide `default=...` for non-optional struct fields in `#derive(FromJson)` structs (or type them as `T?`).
- Note `Number(port, ..)` includes `..` because MoonBit's `Json::Number` has an optional `repr~` field.
