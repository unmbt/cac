///|
pub impl Show for MriError with fn output(self, logger) {
  match self {
    DotPathConflict(path) =>
      logger.write_string("Dot-path conflict at `\{path}`")
  }
}

///|
pub fn ParseConfig::new(
  alias_map~ : Map[String, Array[String]] = Map([]),
  booleans~ : Array[String] = [],
  strings~ : Array[String] = [],
  coerce_numbers~ : Bool = false,
  camel_case~ : Bool = false,
  expand_dot_paths~ : Bool = false,
  allow_negative_numbers~ : Bool = false,
) -> ParseConfig {
  {
    alias_map,
    booleans,
    strings,
    coerce_numbers,
    camel_case,
    expand_dot_paths,
    allow_negative_numbers,
  }
}
