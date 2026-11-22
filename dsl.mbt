///|
priv struct CommandArg {
  required : Bool
  value : String
  variadic : Bool
}

///|
fn find_first_bracket(s : String) -> Int32? {
  let chars = s.to_array()
  for i in 0..<chars.length() {
    if chars[i] == '<' || chars[i] == '[' {
      return Some(i)
    }
  }
  None
}

///|
fn remove_brackets(v : String) -> String {
  match find_first_bracket(v) {
    Some(idx) => v[:idx].trim().to_owned()
    None => v.trim().to_owned()
  }
}

///|
fn parse_command_dsl(
  raw_name : String,
) -> (String, Array[CommandArg]) raise CacError {
  let cmd_name = remove_brackets(raw_name)
  let args : Array[CommandArg] = []
  let seen : Map[String, Bool] = Map([])
  let chars = raw_name.to_array()
  let mut i = 0
  let mut seen_optional = false
  let mut seen_variadic = false

  while i < chars.length() {
    let ch = chars[i]
    if ch == '>' || ch == ']' {
      raise CacError::InvalidDsl(
        "Unexpected closing bracket `\{ch}` in command `\{raw_name}`",
      )
    }
    if ch == '<' || ch == '[' {
      let required = ch == '<'
      let close_ch = if required { '>' } else { ']' }
      let start = i + 1
      let mut j = start
      while j < chars.length() && chars[j] != close_ch {
        if chars[j] == '<' || chars[j] == '[' {
          raise CacError::InvalidDsl("Nested bracket in command `\{raw_name}`")
        }
        j += 1
      }
      if j >= chars.length() {
        raise CacError::InvalidDsl("Unclosed bracket in command `\{raw_name}`")
      }
      let inner = raw_name[start:j].trim().to_owned()
      let (variadic, value) = if inner.has_prefix("...") {
        (true, inner[3:].trim().to_owned())
      } else {
        (false, inner)
      }
      if value.is_empty() {
        raise CacError::InvalidDsl(
          "Empty argument name in command `\{raw_name}`",
        )
      }
      if seen_variadic {
        raise CacError::InvalidDsl(
          "Variadic argument must be last in command `\{raw_name}`",
        )
      }
      if required && seen_optional {
        raise CacError::InvalidDsl(
          "Required argument `<\{value}>` cannot follow an optional argument in command `\{raw_name}`",
        )
      }
      if seen.contains(value) {
        raise CacError::InvalidDsl(
          "Duplicate argument name `\{value}` in command `\{raw_name}`",
        )
      }
      seen[value] = true
      if !required {
        seen_optional = true
      }
      if variadic {
        seen_variadic = true
      }
      args.push({ required, value, variadic, })
      i = j + 1
    } else {
      i += 1
    }
  }

  (cmd_name, args)
}

///|
fn validate_option_brackets(raw_name : String) -> (Bool?, Bool) raise CacError {
  let chars = raw_name.to_array()
  let mut i = 0
  let mut found_required : Bool? = None
  while i < chars.length() {
    let ch = chars[i]
    if ch == '>' || ch == ']' {
      raise CacError::InvalidDsl(
        "Unexpected closing bracket `\{ch}` in option `\{raw_name}`",
      )
    }
    if ch == '<' || ch == '[' {
      let required = ch == '<'
      let close_ch = if required { '>' } else { ']' }
      let start = i + 1
      let mut j = start
      while j < chars.length() && chars[j] != close_ch {
        if chars[j] == '<' || chars[j] == '[' {
          raise CacError::InvalidDsl("Nested bracket in option `\{raw_name}`")
        }
        j += 1
      }
      if j >= chars.length() {
        raise CacError::InvalidDsl("Unclosed bracket in option `\{raw_name}`")
      }
      let inner = raw_name[start:j].trim().to_owned()
      if inner.is_empty() {
        raise CacError::InvalidDsl(
          "Empty value placeholder in option `\{raw_name}`",
        )
      }
      if found_required is None {
        found_required = Some(required)
      }
      i = j + 1
    } else {
      i += 1
    }
  }
  match found_required {
    Some(req) => (Some(req), false)
    None => (None, true)
  }
}

///|
fn strip_leading_dashes(s : String) -> String {
  if s.has_prefix("--") {
    s[2:].to_owned()
  } else if s.has_prefix("-") {
    s[1:].to_owned()
  } else {
    s
  }
}

///|
fn parse_option_dsl(
  raw_name : String,
) -> (String, Array[String], Bool, Bool?, Bool) raise CacError {
  let (required, is_boolean) = validate_option_brackets(raw_name)
  let cleaned = raw_name.replace_all(old=".*", new="")
  let head = remove_brackets(cleaned)
  if head.is_empty() {
    raise CacError::InvalidDsl("Empty option name in `\{raw_name}`")
  }

  let mut negated = false
  let names : Array[String] = []
  for part_view in head.split(",") {
    let trimmed = part_view.trim().to_owned()
    let mut name = strip_leading_dashes(trimmed)
    if name.has_prefix("no-") {
      negated = true
      name = name[3:].to_owned()
    }
    if name.is_empty() {
      raise CacError::InvalidDsl("Invalid option flag in `\{raw_name}`")
    }
    names.push(@mri.camelcase_option_name(name))
  }

  if names.is_empty() {
    raise CacError::InvalidDsl("No option names found in `\{raw_name}`")
  }

  names.sort_by(fn(a, b) { a.length().compare(b.length()) })
  let canonical = names[names.length() - 1]
  (canonical, names, negated, required, is_boolean)
}
