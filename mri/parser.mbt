///|
fn is_negative_number_literal(s : String) -> Bool {
  let chars = s.to_array()
  if chars.length() < 2 || chars[0] != '-' {
    return false
  }
  let mut idx = 1
  let mut int_digits = 0
  while idx < chars.length() && chars[idx] >= '0' && chars[idx] <= '9' {
    int_digits += 1
    idx += 1
  }
  if int_digits == 0 {
    return false
  }
  if idx == chars.length() {
    return true
  }
  if chars[idx] != '.' {
    return false
  }
  idx += 1
  let mut frac_digits = 0
  while idx < chars.length() && chars[idx] >= '0' && chars[idx] <= '9' {
    frac_digits += 1
    idx += 1
  }
  frac_digits > 0 && idx == chars.length()
}

///|
fn try_parse_safe_number(s : String) -> Double? {
  if s.is_empty() {
    return None
  }
  let chars = s.to_array()
  let first = chars[0]
  let last = chars[chars.length() - 1]
  // Reject leading/trailing whitespace or explicit '+' sign
  if first == ' ' ||
    first == '\t' ||
    first == '\n' ||
    first == '\r' ||
    first == '+' ||
    last == ' ' ||
    last == '\t' ||
    last == '\n' ||
    last == '\r' {
    return None
  }
  // Reject leading-zero integers like "00", "007", "-007"
  let start = if first == '-' { 1 } else { 0 }
  if start >= chars.length() {
    return None
  }
  if chars[start] == '0' && start + 1 < chars.length() {
    let after_zero = chars[start + 1]
    if after_zero >= '0' && after_zero <= '9' {
      return None
    }
  }
  let parsed = Some(@string.parse_double(s)) catch { _ => None }
  match parsed {
    Some(d) => if d.is_nan() || d.is_inf() { None } else { Some(d) }
    None => None
  }
}

///|
fn build_alias_closure(
  alias_map : Map[String, Array[String]],
) -> Map[String, Array[String]] {
  let aliases : Map[String, Array[String]] = Map([])
  for name, list in alias_map {
    aliases[name] = list.copy()
  }
  let keys = aliases.keys().collect()
  for name in keys {
    match aliases.get(name) {
      None => ()
      Some(list) =>
        for i in 0..<list.length() {
          let alias_name = list[i]
          let others : Array[String] = []
          for j in 0..<list.length() {
            if j != i {
              others.push(list[j])
            }
          }
          others.push(name)
          aliases[alias_name] = others
        }
    }
  }
  aliases
}

///|
fn expand_flag_set(
  flags : Array[String],
  aliases : Map[String, Array[String]],
) -> Map[String, Bool] {
  let set : Map[String, Bool] = Map([])
  for name in flags {
    set[name] = true
    match aliases.get(name) {
      Some(list) =>
        for a in list {
          set[a] = true
        }
      None => ()
    }
  }
  set
}

///|
fn push_option_value(out : Map[String, Json], key : String, val : Json) -> Unit {
  match out.get(key) {
    None => out[key] = val
    Some(Array(arr)) => {
      arr.push(val)
      out[key] = Json::array(arr)
    }
    Some(prev) => out[key] = Json::array([prev, val])
  }
}

///|
fn coerce_scalar(
  key : String,
  raw : String,
  strings_set : Map[String, Bool],
  coerce_numbers : Bool,
) -> Json {
  if coerce_numbers && !strings_set.contains(key) {
    match try_parse_safe_number(raw) {
      Some(d) => Json::number(d)
      None => Json::string(raw)
    }
  } else {
    Json::string(raw)
  }
}

///|
fn record_flag(
  out : Map[String, Json],
  args_out : Array[String],
  key : String,
  val : String?,
  from_equals : Bool,
  booleans_set : Map[String, Bool],
  strings_set : Map[String, Bool],
  coerce_numbers : Bool,
) -> Unit {
  let json_val : Json = match val {
    None => Json::boolean(true)
    Some(s) =>
      if booleans_set.contains(key) {
        if s == "false" {
          Json::boolean(false)
        } else if s == "true" {
          Json::boolean(true)
        } else if !from_equals {
          // A boolean flag does not consume a non-boolean next token; push it back to args
          args_out.push(s)
          Json::boolean(true)
        } else {
          Json::boolean(!s.is_empty())
        }
      } else {
        coerce_scalar(key, s, strings_set, coerce_numbers)
      }
  }
  push_option_value(out, key, json_val)
}

///|
pub fn parse(
  argv : Array[String],
  config~ : ParseConfig = ParseConfig::new(),
) -> ParsedArgv raise MriError {
  let normalize = fn(k : String) -> String {
    if config.camel_case {
      camelcase_option_name(k)
    } else {
      k
    }
  }
  let norm_alias_map : Map[String, Array[String]] = Map([])
  for k, list in config.alias_map {
    norm_alias_map[normalize(k)] = list.map(normalize)
  }
  let aliases = build_alias_closure(norm_alias_map)
  let booleans_set = expand_flag_set(config.booleans.map(normalize), aliases)
  let strings_set = expand_flag_set(config.strings.map(normalize), aliases)

  let args_out : Array[String] = []
  let raw_rest : Array[String] = []
  let raw_opts : Map[String, Json] = Map([])
  let key_order : Array[String] = []

  fn track_key(k : String) -> Unit {
    if !raw_opts.contains(k) {
      key_order.push(k)
    }
  }

  let mut i = 0
  while i < argv.length() {
    let arg = argv[i]
    if arg == "--" {
      for j in (i + 1)..<argv.length() {
        raw_rest.push(argv[j])
      }
      break
    }

    let chars = arg.to_array()
    let mut dashes = 0
    while dashes < chars.length() && chars[dashes] == '-' {
      dashes += 1
    }

    // Positional arg (no leading '-', or bare '-' / '---' with no flag name)
    if dashes == 0 || dashes == chars.length() {
      args_out.push(arg)
      i += 1
      continue
    }

    let after_dashes = arg[dashes:].to_owned()
    let raw_flag_name = match after_dashes.find("=") {
      Some(eq_idx) => after_dashes[:eq_idx].to_owned()
      None => after_dashes
    }
    let norm_flag_name = normalize(raw_flag_name)
    let is_literal_no = booleans_set.contains(norm_flag_name) ||
      strings_set.contains(norm_flag_name)
    if !is_literal_no &&
      after_dashes.has_prefix("no-") &&
      after_dashes.length() > 3 {
      let neg_key = normalize(after_dashes[3:].to_owned())
      track_key(neg_key)
      raw_opts[neg_key] = Json::boolean(false)
      i += 1
      continue
    }

    let (name, val_opt, from_equals) : (String, String?, Bool) = match
      after_dashes.find("=") {
      Some(eq_idx) => {
        let k = after_dashes[:eq_idx].to_owned()
        let v = after_dashes[eq_idx + 1:].to_owned()
        (k, Some(v), true)
      }
      None => {
        let is_target_boolean = if dashes >= 2 {
          booleans_set.contains(norm_flag_name)
        } else {
          let short_chars = after_dashes.to_array()
          booleans_set.contains(
            normalize(short_chars[short_chars.length() - 1].to_string()),
          )
        }
        if i + 1 < argv.length() &&
          (
            !argv[i + 1].has_prefix("-") ||
            argv[i + 1] == "-" ||
            (
              config.allow_negative_numbers &&
              !is_target_boolean &&
              is_negative_number_literal(argv[i + 1])
            )
          ) {
          i += 1
          (after_dashes, Some(argv[i]), false)
        } else {
          (after_dashes, None, false)
        }
      }
    }

    if dashes >= 2 {
      let norm_name = normalize(name)
      track_key(norm_name)
      record_flag(
        raw_opts,
        args_out,
        norm_name,
        val_opt,
        from_equals,
        booleans_set,
        strings_set,
        config.coerce_numbers,
      )
    } else {
      let short_chars = name.to_array()
      for idx in 0..<short_chars.length() {
        let flag = short_chars[idx].to_string()
        track_key(flag)
        if idx + 1 < short_chars.length() {
          record_flag(
            raw_opts,
            args_out,
            flag,
            None,
            false,
            booleans_set,
            strings_set,
            config.coerce_numbers,
          )
        } else {
          record_flag(
            raw_opts,
            args_out,
            flag,
            val_opt,
            from_equals,
            booleans_set,
            strings_set,
            config.coerce_numbers,
          )
        }
      }
    }
    i += 1
  }

  // Propagate aliases
  let snapshot_keys = key_order.copy()
  for key in snapshot_keys {
    match (raw_opts.get(key), aliases.get(key)) {
      (Some(val), Some(list)) =>
        for alias_name in list {
          if !raw_opts.contains(alias_name) {
            key_order.push(alias_name)
            raw_opts[alias_name] = val
          }
        }
      _ => ()
    }
  }

  // Apply camelCase and dot-path expansion
  let final_opts : Map[String, Json] = Map([])
  for key in key_order {
    match raw_opts.get(key) {
      None => ()
      Some(val) => {
        let normalized_key = normalize(key)
        if config.expand_dot_paths && normalized_key.contains(".") {
          let parts = normalized_key
            .split(".")
            .map(fn(sv) { sv.to_owned() })
            .collect()
          set_dot_prop(final_opts, parts, val)
        } else {
          final_opts[normalized_key] = val
        }
      }
    }
  }

  { args: args_out, raw_rest, options: final_opts, }
}
