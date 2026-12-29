///|
/// Errors raised during low-level argv parsing or dot-path assignment.
#derive(Eq, Debug, ToJson)
pub(all) suberror MriError {
  DotPathConflict(String)
}

///|
/// Human-readable display for `MriError`.
declare pub impl Show for MriError

///|
/// Configuration controlling how `mri` interprets flags, aliases, booleans,
/// forced strings, and optional number coercion.
#derive(Eq, Debug)
pub(all) struct ParseConfig {
  alias_map : Map[String, Array[String]]
  booleans : Array[String]
  strings : Array[String]
  coerce_numbers : Bool
  camel_case : Bool
  expand_dot_paths : Bool
  allow_negative_numbers : Bool
}

///|
/// Result returned by `mri::parse`.
#derive(Eq, Debug, ToJson)
pub(all) struct ParsedArgv {
  args : Array[String]
  raw_rest : Array[String]
  options : Map[String, Json]
}

///|
/// Create a `ParseConfig` with sensible defaults.
declare pub fn ParseConfig::new(
  alias_map? : Map[String, Array[String]],
  booleans? : Array[String],
  strings? : Array[String],
  coerce_numbers? : Bool,
  camel_case? : Bool,
  expand_dot_paths? : Bool,
  allow_negative_numbers? : Bool,
) -> ParseConfig

///|
/// Parse an argument array according to `config`.
declare pub fn parse(
  argv : Array[String],
  config? : ParseConfig,
) -> ParsedArgv raise MriError

///|
/// Convert kebab-case segments before the first `.` to camelCase.
declare pub fn camelcase_option_name(name : String) -> String

///|
/// Write a value into a nested JSON map following dot-separated path segments,
/// supporting numeric array indices (`list.0`, `list.1`).
declare pub fn set_dot_prop(
  target : Map[String, Json],
  keys : Array[String],
  value : Json,
) -> Unit raise MriError
