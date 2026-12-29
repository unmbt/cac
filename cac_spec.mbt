///|
/// Structured error type for CLI definition, parsing, validation, and action execution.
#derive(Eq, Debug, ToJson)
pub(all) suberror CacError {
  InvalidDsl(String)
  UnknownOption(String)
  MissingOptionValue(String)
  MissingRequiredArgs(command~ : String, expected~ : Int32, actual~ : Int32)
  UnusedArgs(command~ : String, args~ : Array[String])
  DotPathConflict(String)
  ActionError(String)
}

///|
/// Human-readable display for `CacError`.
declare pub impl Show for CacError

///|
/// Format `CacError` as a human-readable string via dot syntax.
declare pub fn CacError::to_string(self : CacError) -> String

///|
/// Explicit option value typing / coercion behavior.
#derive(Eq, Debug)
pub(all) enum OptionType {
  Auto
  String
  Number
  Bool
  Array
  Strings
  Numbers
}

///|
/// A section rendered in help text.
#derive(Eq, Debug)
pub(all) struct HelpSection {
  title : String?
  body : String
}

///|
/// Parsed invocation context passed to command actions and returned in `ParseOutcome::Matched`.
#derive(Eq, Debug)
pub(all) struct Context {
  command_name : String
  args : Array[String]
  named_args : Map[String, String]
  variadic_name : String?
  variadic_args : Array[String]
  raw_rest : Array[String]
  options : Json
}

///|
/// Result of `CAC::parse`.
#derive(Eq, Debug)
pub(all) enum ParseOutcome {
  Help(String)
  Version(String)
  Matched(Context)
}

///|
/// Main CLI instance.
declare pub type CAC

///|
/// Registered subcommand or default command.
declare pub type Command

///|
/// Create a new CAC CLI instance.
declare pub fn new(
  name? : String,
  coerce_numbers? : Bool,
  allow_negative_numbers? : Bool,
) -> CAC

///|
/// Get the resolved program name.
declare pub fn CAC::name(self : CAC) -> String

///|
/// Set custom global usage text (default: `<command> [options]`).
declare pub fn CAC::usage(self : CAC, text : String) -> CAC

///|
/// Register a subcommand or default command (`""`).
declare pub fn CAC::command(
  self : CAC,
  raw_name : String,
  description? : String,
  allow_unknown_options? : Bool,
  ignore_option_default_value? : Bool,
) -> Command

///|
/// Add a global option shared across all commands.
declare pub fn CAC::option(
  self : CAC,
  raw_name : String,
  description : String,
  default? : Json,
  option_type? : OptionType,
  negate? : Bool,
) -> CAC

///|
/// Enable `-h, --help` handling with an optional section transformer callback.
declare pub fn CAC::help(
  self : CAC,
  callback? : (Array[HelpSection]) -> Array[HelpSection],
) -> CAC

///|
/// Enable version flag handling (default flags: `-v, --version`).
declare pub fn CAC::version(
  self : CAC,
  version : String,
  custom_flags? : String,
) -> CAC

///|
/// Add a static global example line.
declare pub fn CAC::example(self : CAC, text : String) -> CAC

///|
/// Add a dynamic global example generator receiving the resolved program name.
declare pub fn CAC::example_fn(self : CAC, f : (String) -> String) -> CAC

///|
/// Parse command-line arguments and optionally run matched actions or print help/version.
declare pub fn CAC::parse(
  self : CAC,
  argv? : Array[String],
  run? : Bool,
) -> ParseOutcome raise CacError

///|
/// Run the action of the currently matched command (if any).
declare pub fn CAC::run_matched_command(self : CAC) -> Unit raise CacError

///|
/// Render help text for the matched command or global CLI without side effects.
declare pub fn CAC::render_help(self : CAC) -> String

///|
/// Render version text without side effects.
declare pub fn CAC::render_version(self : CAC) -> String

///|
/// Print rendered help text to stdout.
declare pub fn CAC::output_help(self : CAC) -> Unit

///|
/// Print rendered version text to stdout.
declare pub fn CAC::output_version(self : CAC) -> Unit

///|
/// Get the matched command name after `parse`.
declare pub fn CAC::matched_command_name(self : CAC) -> String?

///|
/// Get the raw arguments passed to the latest `parse` call.
declare pub fn CAC::raw_args(self : CAC) -> Array[String]

///|
/// Set custom usage text for this command.
declare pub fn Command::usage(self : Command, text : String) -> Command

///|
/// Allow unknown options when this command is matched.
declare pub fn Command::allow_unknown_options(self : Command) -> Command

///|
/// Ignore default values of options when this command is matched.
declare pub fn Command::ignore_option_default_value(self : Command) -> Command

///|
/// Add a command-specific option.
declare pub fn Command::option(
  self : Command,
  raw_name : String,
  description : String,
  default? : Json,
  option_type? : OptionType,
  negate? : Bool,
) -> Command

///|
/// Add an alias name for this command (`"!"` marks it as default command).
declare pub fn Command::alias_name(self : Command, name : String) -> Command

///|
/// Add a static example line for this command.
declare pub fn Command::example(self : Command, text : String) -> Command

///|
/// Add a dynamic example generator receiving the resolved program name.
declare pub fn Command::example_fn(
  self : Command,
  f : (String) -> String,
) -> Command

///|
/// Attach an action callback to this command.
declare pub fn Command::action(
  self : Command,
  callback : (Context) -> Unit raise,
) -> Command

///|
/// Render help text for this command without side effects.
declare pub fn Command::render_help(self : Command) -> String

///|
/// Look up a bound positional argument by its DSL name.
declare pub fn Context::arg(self : Context, name : String) -> String?

///|
/// Look up a required bound positional argument by its DSL name.
declare pub fn Context::require_arg(
  self : Context,
  name : String,
) -> String raise CacError

///|
/// Get variadic positional arguments captured by `[...rest]` or `<...rest>`.
declare pub fn Context::rest(self : Context) -> Array[String]

///|
/// Check whether an option key (or dot-separated path) exists in `options`.
declare pub fn Context::has(self : Context, key : String) -> Bool

///|
/// Look up an option value by key or dot-separated path.
declare pub fn Context::get(self : Context, key : String) -> Json?

///|
/// Read a boolean option with a fallback default (`false`).
declare pub fn Context::bool(
  self : Context,
  key : String,
  default? : Bool,
) -> Bool

///|
/// Read a string option value.
declare pub fn Context::string(self : Context, key : String) -> String?

///|
/// Read an `Int` option value (accepts both `Json::Number` and numeric `Json::String`).
declare pub fn Context::int(self : Context, key : String) -> Int32?

///|
/// Read a `Double` option value (accepts both `Json::Number` and numeric `Json::String`).
declare pub fn Context::double(self : Context, key : String) -> Double?

///|
/// Read an array of strings (wraps a single scalar string into a 1-element array).
declare pub fn Context::strings(self : Context, key : String) -> Array[String]

///|
/// Deserialize `self.options` into any `FromJson` type.
declare pub fn[T : @json.FromJson] Context::decode(
  self : Context,
) -> T raise @json.JsonDecodeError
