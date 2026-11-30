///|
#derive(FromJson, ToJson)
struct ServeConfig {
  host : String
  port : Int32
  debug : Bool
}

///|
fn parse_string_array(json : Json) -> Array[String] {
  match json {
    Array(items) => {
      let out : Array[String] = []
      for item in items {
        match item {
          String(s) => out.push(s)
          _ => ()
        }
      }
      out
    }
    _ => []
  }
}

///|
fn parse_alias_map(json : Json) -> Map[String, Array[String]] {
  let out : Map[String, Array[String]] = Map([])
  match json {
    Object(entries) =>
      for k, v in entries {
        out[k] = parse_string_array(v)
      }
    _ => ()
  }
  out
}

///|
fn parse_mri_config(config_json : String) -> @mri.ParseConfig {
  if config_json.trim().is_empty() {
    return @mri.ParseConfig::new(expand_dot_paths=true)
  }
  let parsed : Json? = Some(@json.parse(config_json)) catch { _ => None }
  match parsed {
    Some(Object(map)) => {
      let alias_map = match map.get("alias_map") {
        Some(v) => parse_alias_map(v)
        None => Map([])
      }
      let booleans = match map.get("booleans") {
        Some(v) => parse_string_array(v)
        None => []
      }
      let strings = match map.get("strings") {
        Some(v) => parse_string_array(v)
        None => []
      }
      let coerce_numbers = match map.get("coerce_numbers") {
        Some(True) => true
        _ => false
      }
      let camel_case = match map.get("camel_case") {
        Some(False) => false
        _ => true
      }
      let expand_dot_paths = match map.get("expand_dot_paths") {
        Some(False) => false
        _ => true
      }
      @mri.ParseConfig::new(
        alias_map~,
        booleans~,
        strings~,
        coerce_numbers~,
        camel_case~,
        expand_dot_paths~,
      )
    }
    _ => @mri.ParseConfig::new(expand_dot_paths=true)
  }
}

///|
fn parse_argv_json(argv_json : String) -> Array[String] {
  let parsed : Json? = Some(@json.parse(argv_json)) catch { _ => None }
  match parsed {
    Some(v) => parse_string_array(v)
    None => []
  }
}

///|
fn cac_error_kind(err : @cac.CacError) -> String {
  match err {
    InvalidDsl(_) => "InvalidDsl"
    UnknownOption(_) => "UnknownOption"
    MissingOptionValue(_) => "MissingOptionValue"
    MissingRequiredArgs(..) => "MissingRequiredArgs"
    UnusedArgs(..) => "UnusedArgs"
    DotPathConflict(_) => "DotPathConflict"
    ActionError(_) => "ActionError"
  }
}

///|
fn build_demo_cli() -> @cac.CAC {
  let cli = @cac.new(name="cac-demo")
  cli.option("-c, --config <path>", "Path to config file") |> ignore

  cli
  .command("rm <dir> [...otherDirs]", description="Remove directories")
  .alias_name("remove")
  .option("-r, --recursive", "Remove recursively")
  .option("--force", "Force removal", default=Json::boolean(false))
  .example("cac-demo rm ./dist tmp -r")
  |> ignore

  cli
  .command("build [entry]", description="Bundle a MoonBit package")
  .alias_name("b")
  .option("--target <t>", "Build target", default=Json::string("wasm"))
  .option("--no-minify", "Disable output minification")
  .option("--retry [times]", "Retry failed tasks (optional count)")
  .option("--env.* [value]", "Pass dot-nested environment overrides")
  .option("--tag <tag>", "Attach release tags", option_type=Strings)
  .option("--no-tag", "Skip tagging", negate=false)
  .example("cac-demo build src/main.mbt --no-minify --env.PORT=3000")
  |> ignore

  cli
  .command("serve", description="Start local dev server (FromJson decode demo)")
  .option("--host <host>", "Bind address", default=Json::string("127.0.0.1"))
  .option(
    "--port <port>",
    "Listen port",
    default=Json::number(3000.0),
    option_type=Number,
  )
  .option("--debug", "Enable debug logging", default=Json::boolean(false))
  .example("cac-demo serve --port 8080 --debug")
  |> ignore

  cli.help().version("0.1.1", custom_flags="-v, --version")
}

///|
fn string_array_to_json(items : Array[String]) -> Json {
  Json::array(items.map(fn(s) { Json::string(s) }))
}

///|
fn string_map_to_json(items : Map[String, String]) -> Json {
  let obj : Map[String, Json] = Map([])
  for k, v in items {
    obj[k] = Json::string(v)
  }
  Json::object(obj)
}

///|
/// Parse raw CLI argv using real `unmbt/cac/mri` and return a JSON envelope.
#export_name("run_mri_json")
pub fn run_mri_json(argv_json : String, config_json : String) -> String {
  let argv = parse_argv_json(argv_json)
  let config = parse_mri_config(config_json)
  let out : Map[String, Json] = Map([])
  try @mri.parse(argv, config~) catch {
    err => {
      out["ok"] = Json::boolean(false)
      let err_obj : Map[String, Json] = Map([])
      err_obj["kind"] = Json::string("DotPathConflict")
      err_obj["message"] = Json::string(Show::to_string(err))
      err_obj["detail"] = @json.ToJson::to_json(err)
      out["error"] = Json::object(err_obj)
    }
  } noraise {
    parsed => {
      out["ok"] = Json::boolean(true)
      out["args"] = string_array_to_json(parsed.args)
      out["raw_rest"] = string_array_to_json(parsed.raw_rest)
      out["options"] = Json::object(parsed.options)
    }
  }
  Json::object(out).stringify()
}

///|
/// Run the demo `unmbt/cac` CLI against arbitrary argv with `run=false`
/// and return a structured JSON envelope.
#export_name("run_cac_demo_json")
pub fn run_cac_demo_json(argv_json : String) -> String {
  let argv = parse_argv_json(argv_json)
  let cli = build_demo_cli()
  let out : Map[String, Json] = Map([])
  try cli.parse(argv~, run=false) catch {
    err => {
      out["ok"] = Json::boolean(false)
      let err_obj : Map[String, Json] = Map([])
      err_obj["kind"] = Json::string(cac_error_kind(err))
      err_obj["message"] = Json::string(Show::to_string(err))
      err_obj["detail"] = @json.ToJson::to_json(err)
      out["error"] = Json::object(err_obj)
    }
  } noraise {
    Help(text) => {
      out["ok"] = Json::boolean(true)
      out["kind"] = Json::string("help")
      out["text"] = Json::string(text)
    }
    Version(text) => {
      out["ok"] = Json::boolean(true)
      out["kind"] = Json::string("version")
      out["text"] = Json::string(text)
    }
    Matched(ctx) => {
      out["ok"] = Json::boolean(true)
      out["kind"] = Json::string("matched")
      out["command"] = Json::string(ctx.command_name)
      out["args"] = string_array_to_json(ctx.args)
      out["named_args"] = string_map_to_json(ctx.named_args)
      out["variadic_name"] = match ctx.variadic_name {
        Some(name) => Json::string(name)
        None => Json::null()
      }
      out["variadic_args"] = string_array_to_json(ctx.variadic_args)
      out["raw_rest"] = string_array_to_json(ctx.raw_rest)
      out["options"] = ctx.options
      if ctx.command_name == "serve" {
        let decoded : Result[ServeConfig, _] = Ok(ctx.decode()) catch {
          decode_err => Err(Show::to_string(decode_err))
        }
        match decoded {
          Ok(cfg) => out["decoded"] = @json.ToJson::to_json(cfg)
          Err(msg) => out["decode_error"] = Json::string(msg)
        }
      }
    }
  }
  Json::object(out).stringify()
}
