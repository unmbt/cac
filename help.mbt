///|
fn pad_right(str : String, length : Int32) -> String {
  if str.length() >= length {
    return str
  }
  let buf = StringBuilder()
  buf.write_string(str)
  for _ in 0..<(length - str.length()) {
    buf.write_char(' ')
  }
  buf.to_string()
}

///|
fn longest_len(items : Array[String]) -> Int32 {
  let mut best = 0
  for s in items {
    if s.length() > best {
      best = s.length()
    }
  }
  best
}

///|
fn format_default_value(val : Json) -> String {
  match val {
    String(s) => s
    True => "true"
    False => "false"
    Number(n, repr~) =>
      match repr {
        Some(r) => r
        None => n.to_string()
      }
    Null => "null"
    other => other.stringify()
  }
}

///|
pub fn Command::render_help(self : Command) -> String {
  let cli = match self.cli {
    Some(c) => c
    None => return ""
  }
  let bin = if cli.name_str.is_empty() { "cli" } else { cli.name_str }
  let global_cmd = cli.global_command
  let commands = cli.commands

  let header = match global_cmd.version_number {
    Some(v) => "\{bin}/\{v}"
    None => bin
  }

  let mut sections : Array[HelpSection] = [{ title: None, body: header, }]

  let usage_body = match self.usage_text {
    Some(u) => "  $ \{bin} \{u}"
    None =>
      if self.raw_name.is_empty() {
        "  $ \{bin}"
      } else {
        "  $ \{bin} \{self.raw_name}"
      }
  }
  sections.push({ title: Some("Usage"), body: usage_body, })

  let show_commands = (self.is_global || self.is_default_command()) &&
    !commands.is_empty()
  if show_commands {
    let max_cmd_len = longest_len(commands.map(fn(c) { c.raw_name }))
    let cmd_lines = commands.map(fn(c) {
      "  \{pad_right(c.raw_name, max_cmd_len)}  \{c.description}"
    })
    let info_lines = commands.map(fn(c) {
      if c.name.is_empty() {
        "  $ \{bin} --help"
      } else {
        "  $ \{bin} \{c.name} --help"
      }
    })
    sections.push({ title: Some("Commands"), body: cmd_lines.join("\n"), })
    sections.push({
      title: Some("For more info, run any command with the `--help` flag"),
      body: info_lines.join("\n"),
    })
  }

  let opts : Array[OptionDef] = []
  if self.is_global {
    for o in global_cmd.options {
      opts.push(o)
    }
  } else {
    let cmd_names : Map[String, Bool] = Map([])
    for o in self.options {
      opts.push(o)
      for n in o.names {
        cmd_names[n] = true
      }
    }
    for g in global_cmd.options {
      if !cmd_names.contains(g.name) &&
        (self.is_default_command() || g.name != "version") {
        opts.push(g)
      }
    }
  }

  if !opts.is_empty() {
    let max_opt_len = longest_len(opts.map(fn(o) { o.raw_name }))
    let opt_lines = opts.map(fn(o) {
      let base = "  \{pad_right(o.raw_name, max_opt_len)}  \{o.description}"
      match o.default_val {
        Some(d) => "\{base} (default: \{format_default_value(d)})"
        None => base
      }
    })
    sections.push({ title: Some("Options"), body: opt_lines.join("\n"), })
  }

  if !self.examples.is_empty() {
    let ex_lines = self.examples.map(fn(ex) {
      match ex {
        Text(s) => s
        Fn(f) => f(bin)
      }
    })
    sections.push({ title: Some("Examples"), body: ex_lines.join("\n"), })
  }

  match global_cmd.help_callback {
    Some(cb) => sections = cb(sections)
    None => ()
  }

  sections
  .map(fn(section) {
    match section.title {
      Some(t) => "\{t}:\n\{section.body}"
      None => section.body
    }
  })
  .join("\n\n")
}

///|
pub fn CAC::render_help(self : CAC) -> String {
  match self.matched_command {
    Some(cmd) => cmd.render_help()
    None => self.global_command.render_help()
  }
}

///|
pub fn CAC::render_version(self : CAC) -> String {
  let bin = if self.name_str.is_empty() { "cli" } else { self.name_str }
  match self.global_command.version_number {
    Some(v) => "\{bin}/\{v}"
    None => bin
  }
}

///|
pub fn CAC::output_help(self : CAC) -> Unit {
  println(self.render_help())
}

///|
pub fn CAC::output_version(self : CAC) -> Unit {
  println(self.render_version())
}
