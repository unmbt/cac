///|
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

  try cli.help().version("0.1.0").parse() catch {
    err => println("Error: \{err}")
  } noraise {
    _ => ()
  }
}
