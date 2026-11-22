///|
#derive(Debug, FromJson)
struct ServeConfig {
  host : String
  port : Int32
  debug : Bool
}

///|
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
    match ctx.options {
      { "host": String(host), "port": Number(port, ..), .. } =>
        println("Pattern matched: \{host}:\{port}")
      _ => ()
    }
    let cfg : ServeConfig = ctx.decode()
    println(
      "Decoded config: host=\{cfg.host} port=\{cfg.port} debug=\{cfg.debug}",
    )
  })
  |> ignore

  try cli.help().version("0.1.0").parse() catch {
    err => println("Error: \{err}")
  } noraise {
    _ => ()
  }
}
