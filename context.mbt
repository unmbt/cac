///|
pub impl Show for CacError with fn output(self, logger) {
  match self {
    InvalidDsl(msg) => logger.write_string("Invalid DSL: \{msg}")
    UnknownOption(flag) => logger.write_string("Unknown option `\{flag}`")
    MissingOptionValue(raw_name) =>
      logger.write_string("Option `\{raw_name}` value is missing")
    MissingRequiredArgs(command~, expected~, actual~) =>
      logger.write_string(
        "Missing required args for command `\{command}` (expected at least \{expected}, got \{actual})",
      )
    UnusedArgs(command~, args~) => {
      let formatted = args.map(fn(a) { "`\{a}`" }).join(", ")
      logger.write_string("Unused args for command `\{command}`: \{formatted}")
    }
    DotPathConflict(path) =>
      logger.write_string("Dot-path conflict at `\{path}`")
    ActionError(msg) => logger.write_string("Action failed: \{msg}")
  }
}

///|
pub extend CacError with Show::{to_string}

///|
pub fn Context::arg(self : Context, name : String) -> String? {
  self.named_args.get(name)
}

///|
pub fn Context::require_arg(
  self : Context,
  name : String,
) -> String raise CacError {
  match self.named_args.get(name) {
    Some(v) => v
    None =>
      raise MissingRequiredArgs(
        command=self.command_name,
        expected=1,
        actual=self.args.length(),
      )
  }
}

///|
pub fn Context::rest(self : Context) -> Array[String] {
  self.variadic_args
}

///|
fn lookup_json_path(root : Json, key : String) -> Json? {
  match root {
    Object(map) =>
      match map.get(key) {
        Some(v) => Some(v)
        None =>
          if key.contains(".") {
            let parts = key.split(".").map(fn(sv) { sv.to_owned() }).collect()
            let mut cur : Json = root
            for part in parts {
              match cur {
                Object(m) =>
                  match m.get(part) {
                    Some(next) => cur = next
                    None => return None
                  }
                Array(arr) => {
                  let idx = Some(@string.parse_int(part)) catch { _ => None }
                  match idx {
                    Some(i) if i >= 0 && i < arr.length() => cur = arr[i]
                    _ => return None
                  }
                }
                _ => return None
              }
            }
            Some(cur)
          } else {
            None
          }
      }
    _ => None
  }
}

///|
pub fn Context::get(self : Context, key : String) -> Json? {
  lookup_json_path(self.options, key)
}

///|
pub fn Context::has(self : Context, key : String) -> Bool {
  self.get(key) is Some(_)
}

///|
fn Context::get_scalar(self : Context, key : String) -> Json? {
  match self.get(key) {
    Some(Array(arr)) =>
      if arr.is_empty() {
        None
      } else {
        Some(arr[arr.length() - 1])
      }
    other => other
  }
}

///|
pub fn Context::bool(
  self : Context,
  key : String,
  default~ : Bool = false,
) -> Bool {
  match self.get_scalar(key) {
    Some(True) => true
    Some(False) => false
    Some(String("true")) => true
    Some(String("false")) => false
    Some(Number(n, ..)) => n != 0.0
    _ => default
  }
}

///|
pub fn Context::string(self : Context, key : String) -> String? {
  match self.get_scalar(key) {
    Some(String(s)) => Some(s)
    Some(Number(n, repr~)) =>
      match repr {
        Some(r) => Some(r)
        None => Some(n.to_string())
      }
    _ => None
  }
}

///|
pub fn Context::int(self : Context, key : String) -> Int32? {
  match self.get_scalar(key) {
    Some(Number(n, ..)) => Some(n.to_int())
    Some(String(s)) => Some(@string.parse_int(s)) catch { _ => None }
    _ => None
  }
}

///|
pub fn Context::double(self : Context, key : String) -> Double? {
  match self.get_scalar(key) {
    Some(Number(n, ..)) => Some(n)
    Some(String(s)) => Some(@string.parse_double(s)) catch { _ => None }
    _ => None
  }
}

///|
pub fn Context::strings(self : Context, key : String) -> Array[String] {
  match self.get(key) {
    Some(Array(arr)) => {
      let out : Array[String] = []
      for item in arr {
        match item {
          String(s) => out.push(s)
          Number(n, repr~) =>
            match repr {
              Some(r) => out.push(r)
              None => out.push(n.to_string())
            }
          True => out.push("true")
          False => out.push("false")
          _ => ()
        }
      }
      out
    }
    Some(String(s)) => [s]
    Some(Number(n, repr~)) =>
      match repr {
        Some(r) => [r]
        None => [n.to_string()]
      }
    _ => []
  }
}

///|
pub fn[T : @json.FromJson] Context::decode(
  self : Context,
) -> T raise @json.JsonDecodeError {
  @json.from_json(self.options)
}
