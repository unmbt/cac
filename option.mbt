///|
priv struct OptionDef {
  raw_name : String
  description : String
  name : String
  names : Array[String]
  is_boolean : Bool
  required : Bool?
  negated : Bool
  default_val : Json?
  option_type : OptionType
}

///|
fn OptionDef::parse(
  raw_name : String,
  description : String,
  default_val : Json?,
  option_type : OptionType,
) -> OptionDef raise CacError {
  let (name, names, negated, required, is_boolean) = parse_option_dsl(raw_name)
  let effective_default = match (negated, default_val) {
    (true, None) => Some(Json::boolean(true))
    (_, d) => d
  }
  {
    raw_name,
    description,
    name,
    names,
    is_boolean,
    required,
    negated,
    default_val: effective_default,
    option_type,
  }
}

///|
fn option_root_name(name : String) -> String {
  match name.find(".") {
    Some(idx) => name[:idx].to_owned()
    None => name
  }
}

///|
fn build_mri_config(
  options : Array[OptionDef],
  coerce_numbers : Bool,
) -> @mri.ParseConfig {
  let alias_map : Map[String, Array[String]] = Map([])
  let booleans : Array[String] = []
  let strings : Array[String] = []

  for i in 0..<options.length() {
    let opt = options[i]
    if opt.names.length() > 1 {
      let rest : Array[String] = []
      for j in 1..<opt.names.length() {
        rest.push(opt.names[j])
      }
      alias_map[opt.names[0]] = rest
    }

    let treat_as_bool = opt.is_boolean || opt.option_type == OptionType::Bool
    if treat_as_bool {
      if opt.negated {
        let mut has_valued_same_name = false
        for j in 0..<options.length() {
          if j != i && options[j].required is Some(_) {
            for other_name in options[j].names {
              if opt.names.contains(other_name) {
                has_valued_same_name = true
              }
            }
          }
        }
        if !has_valued_same_name {
          booleans.push(opt.names[0])
        }
      } else {
        booleans.push(opt.names[0])
      }
    }

    if opt.option_type == OptionType::String ||
      opt.option_type == OptionType::Strings {
      strings.push(opt.names[0])
    }
  }

  @mri.ParseConfig::new(
    alias_map~,
    booleans~,
    strings~,
    coerce_numbers~,
    camel_case=true,
    expand_dot_paths=false,
  )
}

///|
fn coerce_json_to_number(v : Json) -> Json {
  match v {
    Number(_, ..) => v
    String(s) => Json::number(@string.parse_double(s)) catch { _ => v }
    _ => v
  }
}

///|
fn coerce_json_to_string(v : Json) -> Json {
  match v {
    String(_) => v
    Number(n, repr~) =>
      match repr {
        Some(r) => Json::string(r)
        None => Json::string(n.to_string())
      }
    True => Json::string("true")
    False => Json::string("false")
    Null => Json::string("")
    _ => v
  }
}

///|
fn coerce_json_to_bool(v : Json) -> Json {
  match v {
    True | False => v
    String("false") | String("") => Json::boolean(false)
    String(_) => Json::boolean(true)
    Number(n, ..) => Json::boolean(n != 0.0)
    Null => Json::boolean(false)
    _ => Json::boolean(true)
  }
}

///|
fn apply_option_type(options_map : Map[String, Json], opt : OptionDef) -> Unit {
  let root = option_root_name(opt.name)
  match options_map.get(root) {
    None => ()
    Some(val) => {
      let transformed : Json = match opt.option_type {
        OptionType::Auto => val
        OptionType::String => coerce_json_to_string(val)
        OptionType::Number => coerce_json_to_number(val)
        OptionType::Bool => coerce_json_to_bool(val)
        OptionType::Array =>
          match val {
            Array(_) => val
            other => Json::array([other])
          }
        OptionType::Strings =>
          match val {
            Array(arr) => Json::array(arr.map(coerce_json_to_string))
            other => Json::array([coerce_json_to_string(other)])
          }
        OptionType::Numbers =>
          match val {
            Array(arr) => Json::array(arr.map(coerce_json_to_number))
            other => Json::array([coerce_json_to_number(other)])
          }
      }
      options_map[root] = transformed
    }
  }
}
