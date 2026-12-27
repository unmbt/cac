///|
priv enum ExampleItem {
  Text(String)
  Fn((String) -> String)
}

///|
priv struct CommandSummary {
  raw_name : String
  name : String
  description : String
}

///|
priv struct SharedMeta {
  mut name_str : String
  global_options : Array[OptionDef]
  mut version_number : String?
  mut help_callback : ((Array[HelpSection]) -> Array[HelpSection])?
  command_summaries : Array[CommandSummary]
}

///|
pub struct Command {
  priv raw_name : String
  priv description : String
  priv meta : SharedMeta
  priv options : Array[OptionDef]
  priv alias_names : Array[String]
  priv name : String
  priv args : Array[CommandArg]
  priv mut allow_unknown : Bool
  priv mut ignore_default : Bool
  priv mut usage_text : String?
  priv examples : Array[ExampleItem]
  priv mut command_action : ((Context) -> Unit raise)?
  priv is_global : Bool
  priv dsl_errors : Array[CacError]
}

///|
fn Command::new_global(meta : SharedMeta) -> Command {
  {
    raw_name: "@@global@@",
    description: "",
    meta,
    options: meta.global_options,
    alias_names: [],
    name: "@@global@@",
    args: [],
    allow_unknown: false,
    ignore_default: false,
    usage_text: Some("<command> [options]"),
    examples: [],
    command_action: None,
    is_global: true,
    dsl_errors: [],
  }
}

///|
fn Command::new_internal(
  raw_name : String,
  description : String,
  allow_unknown : Bool,
  ignore_default : Bool,
  meta : SharedMeta,
  is_global : Bool,
) -> Command {
  let dsl_errors : Array[CacError] = []
  let (name, args) = if is_global {
    (raw_name, [])
  } else {
    parse_command_dsl(raw_name) catch {
      err => {
        dsl_errors.push(err)
        (remove_brackets(raw_name), [])
      }
    }
  }
  {
    raw_name,
    description,
    meta,
    options: [],
    alias_names: [],
    name,
    args,
    allow_unknown,
    ignore_default,
    usage_text: None,
    examples: [],
    command_action: None,
    is_global,
    dsl_errors,
  }
}

///|
pub fn Command::usage(self : Command, text : String) -> Command {
  self.usage_text = Some(text)
  self
}

///|
pub fn Command::allow_unknown_options(self : Command) -> Command {
  self.allow_unknown = true
  self
}

///|
pub fn Command::ignore_option_default_value(self : Command) -> Command {
  self.ignore_default = true
  self
}

///|
pub fn Command::option(
  self : Command,
  raw_name : String,
  description : String,
  default? : Json,
  option_type~ : OptionType = Auto,
  negate~ : Bool = true,
) -> Command {
  try
    OptionDef::parse(raw_name, description, default, option_type, negate)
  catch {
    err => self.dsl_errors.push(err)
  } noraise {
    opt => self.options.push(opt)
  }
  self
}

///|
pub fn Command::alias_name(self : Command, name : String) -> Command {
  self.alias_names.push(name)
  self
}

///|
pub fn Command::example(self : Command, text : String) -> Command {
  self.examples.push(Text(text))
  self
}

///|
pub fn Command::example_fn(self : Command, f : (String) -> String) -> Command {
  self.examples.push(Fn(f))
  self
}

///|
pub fn Command::action(
  self : Command,
  callback : (Context) -> Unit raise,
) -> Command {
  self.command_action = Some(callback)
  self
}

///|
fn Command::is_matched(self : Command, name : String) -> Bool {
  self.name == name || self.alias_names.contains(name)
}

///|
fn Command::is_default_command(self : Command) -> Bool {
  !self.is_global && (self.name.is_empty() || self.alias_names.contains("!"))
}

///|
fn effective_options(cmd : Command?, global_cmd : Command) -> Array[OptionDef] {
  let out : Array[OptionDef] = []
  match cmd {
    None =>
      for o in global_cmd.options {
        out.push(o)
      }
    Some(c) => {
      let cmd_names : Map[String, Bool] = Map([])
      for o in c.options {
        for n in o.names {
          cmd_names[n] = true
        }
      }
      for g in global_cmd.options {
        if !cmd_names.contains(g.name) {
          let remaining_names = g.names.filter(fn(n) { !cmd_names.contains(n) })
          if !remaining_names.is_empty() {
            out.push({ ..g, names: remaining_names, })
          }
        }
      }
      for o in c.options {
        out.push(o)
      }
    }
  }
  out
}

///|
fn options_has_name(opts : Array[OptionDef], name : String) -> Bool {
  let root = option_root_name(name)
  for opt in opts {
    if opt.names.contains(root) {
      return true
    }
  }
  false
}

///|
fn Command::check_unknown_options(
  self : Command,
  options_map : Map[String, Json],
  global_cmd : Command,
) -> Unit raise CacError {
  if self.allow_unknown {
    return
  }
  let all_opts = effective_options(Some(self), global_cmd)
  for name, _ in options_map {
    if name != "--" && !options_has_name(all_opts, name) {
      let flag = if name.length() > 1 { "--\{name}" } else { "-\{name}" }
      raise UnknownOption(flag)
    }
  }
}

///|
fn Command::check_option_value(
  self : Command,
  options_map : Map[String, Json],
  global_cmd : Command,
) -> Unit raise CacError {
  let all_opts = effective_options(Some(self), global_cmd)
  for opt in all_opts {
    if opt.required == Some(true) {
      let root = option_root_name(opt.name)
      match options_map.get(root) {
        Some(True) => raise MissingOptionValue(opt.raw_name)
        Some(False) => {
          let mut has_negated = false
          for other in all_opts {
            if other.negated && other.names.contains(opt.name) {
              has_negated = true
            }
          }
          if !has_negated {
            raise MissingOptionValue(opt.raw_name)
          }
        }
        _ => ()
      }
    }
  }
}

///|
fn Command::check_required_args(
  self : Command,
  args : Array[String],
) -> Unit raise CacError {
  let mut min_count = 0
  for arg in self.args {
    if arg.required {
      min_count += 1
    }
  }
  if args.length() < min_count {
    raise MissingRequiredArgs(
      command=self.raw_name,
      expected=min_count,
      actual=args.length(),
    )
  }
}

///|
fn Command::check_unused_args(
  self : Command,
  args : Array[String],
) -> Unit raise CacError {
  for arg in self.args {
    if arg.variadic {
      return
    }
  }
  if args.length() > self.args.length() {
    let extra : Array[String] = []
    for i in self.args.length()..<args.length() {
      extra.push(args[i])
    }
    raise UnusedArgs(command=self.raw_name, args=extra)
  }
}

///|
fn Command::bind_context(
  self : Command,
  command_name : String,
  args : Array[String],
  raw_rest : Array[String],
  options : Json,
) -> Context {
  let named_args : Map[String, String] = Map([])
  let mut variadic_name : String? = None
  let variadic_args : Array[String] = []

  for i in 0..<self.args.length() {
    let spec = self.args[i]
    if spec.variadic {
      variadic_name = Some(spec.value)
      for j in i..<args.length() {
        variadic_args.push(args[j])
      }
      break
    } else if i < args.length() {
      named_args[spec.value] = args[i]
    }
  }

  {
    command_name,
    args,
    named_args,
    variadic_name,
    variadic_args,
    raw_rest,
    options,
  }
}
