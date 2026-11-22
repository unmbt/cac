///|
fn main {
  let cli = @cac.new(name="basic-cli")
  cli
  .option(
    "--type <type>",
    "Choose a project type",
    default=Json::string("node"),
  )
  .option("-v, --verbose", "Enable verbose logs")
  .help()
  .version("0.1.0")
  |> ignore

  try cli.parse() catch {
    err => println("Error: \{err}")
  } noraise {
    @cac.ParseOutcome::Help(_) | @cac.ParseOutcome::Version(_) => ()
    @cac.ParseOutcome::Matched(ctx) => {
      println("args=\{ctx.args.join(", ")}")
      let project_type = ctx.string("type").unwrap_or("none")
      println("type=\{project_type}")
      println("verbose=\{ctx.bool("verbose")}")
    }
  }
}
