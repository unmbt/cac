///|
pub struct CAC {
  priv mut name_str : String
  priv coerce_numbers : Bool
  priv commands : Array[Command]
  priv global_command : Command
  priv mut matched_command : Command?
  priv mut matched_command_name_val : String?
  priv mut raw_args_val : Array[String]
  priv mut last_context : Context?
  priv mut show_help_on_exit : Bool
  priv mut show_version_on_exit : Bool
}

///|
pub fn new(name~ : String = "", coerce_numbers~ : Bool = false) -> CAC {
  let global_cmd = Command::new_global()
  let cli : CAC = {
    name_str: name,
    coerce_numbers,
    commands: [],
    global_command: global_cmd,
    matched_command: None,
    matched_command_name_val: None,
    raw_args_val: [],
    last_context: None,
    show_help_on_exit: false,
    show_version_on_exit: false,
  }
  global_cmd.cli = Some(cli)
  cli
}

///|
pub fn CAC::name(self : CAC) -> String {
  self.name_str
}

///|
pub fn CAC::usage(self : CAC, text : String) -> CAC {
  ignore(self.global_command.usage(text))
  self
}

///|
pub fn CAC::command(
  self : CAC,
  raw_name : String,
  description~ : String = "",
  allow_unknown_options~ : Bool = false,
  ignore_option_default_value~ : Bool = false,
) -> Command {
  let cmd = Command::new_internal(
    raw_name, description, allow_unknown_options, ignore_option_default_value, self,
    false,
  )
  self.commands.push(cmd)
  cmd
}

///|
pub fn CAC::option(
  self : CAC,
  raw_name : String,
  description : String,
  default? : Json,
  option_type~ : OptionType = OptionType::Auto,
) -> CAC {
  ignore(
    self.global_command.option(raw_name, description, default?, option_type~),
  )
  self
}

///|
pub fn CAC::help(
  self : CAC,
  callback? : (Array[HelpSection]) -> Array[HelpSection],
) -> CAC {
  ignore(self.global_command.option("-h, --help", "Display this message"))
  self.global_command.help_callback = callback
  self.show_help_on_exit = true
  self
}

///|
pub fn CAC::version(
  self : CAC,
  version : String,
  custom_flags~ : String = "-v, --version",
) -> CAC {
  self.global_command.version_number = Some(version)
  ignore(self.global_command.option(custom_flags, "Display version number"))
  self.show_version_on_exit = true
  self
}

///|
pub fn CAC::example(self : CAC, text : String) -> CAC {
  ignore(self.global_command.example(text))
  self
}

///|
pub fn CAC::example_fn(self : CAC, f : (String) -> String) -> CAC {
  ignore(self.global_command.example_fn(f))
  self
}

///|
pub fn CAC::matched_command_name(self : CAC) -> String? {
  self.matched_command_name_val
}

///|
pub fn CAC::raw_args(self : CAC) -> Array[String] {
  self.raw_args_val
}

///|
fn CAC::check_dsl_errors(self : CAC) -> Unit raise CacError {
  if !self.global_command.dsl_errors.is_empty() {
    raise self.global_command.dsl_errors[0]
  }
  for cmd in self.commands {
    if !cmd.dsl_errors.is_empty() {
      raise cmd.dsl_errors[0]
    }
  }
}

///|
fn CAC::mri_parse_for_command(
  self : CAC,
  argv : Array[String],
  cmd : Command?,
) -> (Array[String], Array[String], Map[String, Json]) raise CacError {
  let cli_options : Array[OptionDef] = []
  for o in self.global_command.options {
    cli_options.push(o)
  }
  match cmd {
    Some(c) =>
      for o in c.options {
        cli_options.push(o)
      }
    None => ()
  }

  let mri_cfg = build_mri_config(cli_options, self.coerce_numbers)
  let parsed = @mri.parse(argv, config=mri_cfg) catch {
    @mri.MriError::DotPathConflict(path) =>
      raise CacError::DotPathConflict(path)
  }

  let options_map : Map[String, Json] = Map([])
  options_map["--"] = Json::array(
    parsed.raw_rest.map(fn(s) { Json::string(s) }),
  )

  let ignore_default = match cmd {
    Some(c) if c.ignore_default => true
    _ => self.global_command.ignore_default
  }

  if !ignore_default {
    for opt in cli_options {
      match opt.default_val {
        Some(def_val) =>
          for n in opt.names {
            options_map[n] = def_val
          }
        None => ()
      }
    }
  }

  for key, val in parsed.options {
    if key.contains(".") {
      let parts = key.split(".").map(fn(sv) { sv.to_owned() }).collect()
      @mri.set_dot_prop(options_map, parts, val) catch {
        @mri.MriError::DotPathConflict(path) =>
          raise CacError::DotPathConflict(path)
      }
    } else {
      options_map[key] = val
    }
  }

  for opt in cli_options {
    apply_option_type(options_map, opt)
  }

  (parsed.args, parsed.raw_rest, options_map)
}

///|
pub fn CAC::parse(
  self : CAC,
  argv? : Array[String],
  run~ : Bool = true,
) -> ParseOutcome raise CacError {
  // Stage 1a: Check any deferred DSL errors
  self.check_dsl_errors()

  // Reset transient state from any previous parse call
  self.matched_command = None
  self.matched_command_name_val = None
  self.last_context = None

  // Resolve argv & fallback program name
  let user_argv = match argv {
    Some(a) => {
      if self.name_str.is_empty() {
        self.name_str = "cli"
      }
      a
    }
    None => {
      let (detected_name, runtime_args) = runtime_argv_and_name()
      if self.name_str.is_empty() {
        self.name_str = match detected_name {
          Some(n) if !n.is_empty() => n
          _ => "cli"
        }
      }
      runtime_args
    }
  }
  self.raw_args_val = user_argv

  // Stage 1b & Stage 2: Resolve subcommand or default command using command-specific mri options
  let mut matched_cmd : Command? = None
  let mut matched_name : String? = None
  let mut final_args : Array[String] = []
  let mut final_rest : Array[String] = []
  let mut final_opts : Map[String, Json] = Map([])

  for cmd in self.commands {
    let (args, rest, opts) = self.mri_parse_for_command(user_argv, Some(cmd))
    if !args.is_empty() && cmd.is_matched(args[0]) {
      matched_cmd = Some(cmd)
      matched_name = Some(args[0])
      let remaining : Array[String] = []
      for i in 1..<args.length() {
        remaining.push(args[i])
      }
      final_args = remaining
      final_rest = rest
      final_opts = opts
      break
    }
  }

  if matched_cmd is None {
    for cmd in self.commands {
      if cmd.is_default_command() {
        let (args, rest, opts) = self.mri_parse_for_command(
          user_argv,
          Some(cmd),
        )
        matched_cmd = Some(cmd)
        final_args = args
        final_rest = rest
        final_opts = opts
        break
      }
    }
  }

  if matched_cmd is None {
    let (args, rest, opts) = self.mri_parse_for_command(user_argv, None)
    final_args = args
    final_rest = rest
    final_opts = opts
  }

  self.matched_command = matched_cmd
  self.matched_command_name_val = matched_name

  // Stage 3a: Short-circuit Help / Version
  if self.show_help_on_exit && final_opts.get("help") is Some(True) {
    let text = self.render_help()
    if run {
      println(text)
    }
    self.matched_command = None
    self.matched_command_name_val = None
    return ParseOutcome::Help(text)
  }

  if self.show_version_on_exit &&
    final_opts.get("version") is Some(True) &&
    self.matched_command_name_val is None {
    let text = self.render_version()
    if run {
      println(text)
    }
    self.matched_command = None
    self.matched_command_name_val = None
    return ParseOutcome::Version(text)
  }

  // Stage 3b: Validation & Context binding
  let options_json = Json::object(final_opts)
  let ctx : Context = match matched_cmd {
    Some(cmd) => {
      cmd.check_unknown_options(final_opts, self.global_command)
      cmd.check_option_value(final_opts, self.global_command)
      cmd.check_required_args(final_args)
      cmd.check_unused_args(final_args)
      let cmd_name = match matched_name {
        Some(n) => n
        None => cmd.name
      }
      cmd.bind_context(cmd_name, final_args, final_rest, options_json)
    }
    None =>
      {
        command_name: "",
        args: final_args,
        named_args: Map([]),
        variadic_name: None,
        variadic_args: [],
        raw_rest: final_rest,
        options: options_json,
      }
  }

  self.last_context = Some(ctx)

  // Stage 4: Optional action dispatch
  if run {
    self.run_matched_command()
  }

  ParseOutcome::Matched(ctx)
}

///|
pub fn CAC::run_matched_command(self : CAC) -> Unit raise CacError {
  match (self.matched_command, self.last_context) {
    (Some(cmd), Some(ctx)) =>
      match cmd.command_action {
        Some(action_fn) =>
          action_fn(ctx) catch {
            err => raise CacError::ActionError(err.to_string())
          }
        None => ()
      }
    _ => ()
  }
}
