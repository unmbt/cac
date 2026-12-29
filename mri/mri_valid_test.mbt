///|
test "mri/valid/basic long and positional args" {
  let res = @mri.parse(["foo", "bar", "--type", "ok", "--flag", "baz"])
  assert_eq(res.args, ["foo", "bar"])
  assert_eq(res.raw_rest, [])
  json_inspect(res.options, content={ "type": "ok", "flag": "baz" })
}

///|
test "mri/valid/long option with equals and empty value" {
  let res = @mri.parse(["--foo=bar", "--empty=", "--bare"])
  assert_eq(res.args, [])
  json_inspect(res.options, content={ "foo": "bar", "empty": "", "bare": true })
}

///|
test "mri/valid/short options and grouped short flags" {
  let res = @mri.parse(["-a", "-bcd", "val", "-p=8080", "-"])
  assert_eq(res.args, ["-"])
  json_inspect(res.options, content={
    "a": true,
    "b": true,
    "c": true,
    "d": "val",
    "p": "8080",
  })
}

///|
test "mri/valid/boolean flags push non-bool value back to args" {
  let cfg = @mri.ParseConfig::new(booleans=["verbose", "f"])
  let res = @mri.parse(
    ["--verbose", "build", "-f", "entry.mbt", "--verbose=false"],
    config=cfg,
  )
  assert_eq(res.args, ["build", "entry.mbt"])
  json_inspect(res.options, content={ "verbose": [true, false], "f": true })
}

///|
test "mri/valid/negated flags" {
  let cfg = @mri.ParseConfig::new(camel_case=true)
  let res = @mri.parse(["--no-color", "--no-clear-screen"], config=cfg)
  assert_eq(res.args, [])
  json_inspect(res.options, content={ "color": false, "clearScreen": false })
}

///|
test "mri/valid/double dash passthrough" {
  let res = @mri.parse(["foo", "--bar", "1", "--", "--baz", "qux"])
  assert_eq(res.args, ["foo"])
  assert_eq(res.raw_rest, ["--baz", "qux"])
  json_inspect(res.options, content={ "bar": "1" })
}

///|
test "mri/valid/repeated options become array" {
  let res = @mri.parse(["--tag", "a", "--tag", "b", "--tag", "c"])
  json_inspect(res.options, content={ "tag": ["a", "b", "c"] })
}

///|
test "mri/valid/aliases propagate bidirectionally and inherit boolean" {
  let cfg = @mri.ParseConfig::new(
    alias_map={ "r": ["recursive"], "p": ["port"] },
    booleans=["recursive"],
  )
  let res = @mri.parse(["-r", "dist", "-p", "3000"], config=cfg)
  assert_eq(res.args, ["dist"])
  json_inspect(res.options, content={
    "r": true,
    "p": "3000",
    "recursive": true,
    "port": "3000",
  })
}

///|
test "mri/valid/dot nested objects and array indices" {
  let cfg = @mri.ParseConfig::new(expand_dot_paths=true)
  let res = @mri.parse(
    [
      "--env.NODE_ENV=prod", "--env.DEBUG", "--list.0", "a", "--list.1", "b", "--nested.arr",
      "x", "--nested.arr", "y",
    ],
    config=cfg,
  )
  json_inspect(res.options, content={
    "env": { "NODE_ENV": "prod", "DEBUG": true },
    "list": ["a", "b"],
    "nested": { "arr": ["x", "y"] },
  })
}

///|
test "mri/valid/safe number coercion protects leading zeros and forced strings" {
  let cfg_default = @mri.ParseConfig::new()
  let r1 = @mri.parse(["--id", "00123", "--port", "3000"], config=cfg_default)
  json_inspect(r1.options, content={ "id": "00123", "port": "3000" })

  let cfg_coerce = @mri.ParseConfig::new(coerce_numbers=true, strings=["ver"])
  let r2 = @mri.parse(
    [
      "--id", "00123", "--zero", "0", "--port", "3000", "--rate", "0.5", "--ver",
      "1.0",
    ],
    config=cfg_coerce,
  )
  json_inspect(r2.options, content={
    "id": "00123",
    "zero": 0,
    "port": 3000,
    "rate": 0.5,
    "ver": "1.0",
  })
}

///|
test "mri/valid/camelcase_option_name only converts before first dot" {
  assert_eq(@mri.camelcase_option_name("clear-screen"), "clearScreen")
  assert_eq(
    @mri.camelcase_option_name("my-env.sub-key-name"),
    "myEnv.sub-key-name",
  )
  assert_eq(@mri.camelcase_option_name("a-b-c"), "aBC")
}

///|
test "mri/valid/camelCase booleans, aliases, literal no-*, and bare dash value" {
  let cfg_camel = @mri.ParseConfig::new(
    alias_map={ "d": ["dryRun"] },
    booleans=["dryRun"],
    camel_case=true,
  )
  let r1 = @mri.parse(["--dry-run", "version"], config=cfg_camel)
  assert_eq(r1.args, ["version"])
  json_inspect(r1.options, content={ "dryRun": true, "d": true })

  let cfg_literal = @mri.ParseConfig::new(
    booleans=["noTag"],
    strings=["tag"],
    camel_case=true,
  )
  let r2 = @mri.parse(["--tag", "next", "--no-tag"], config=cfg_literal)
  assert_eq(r2.args, [])
  json_inspect(r2.options, content={ "tag": "next", "noTag": true })

  let r3 = @mri.parse(["--no-tag", "--tag", "next"], config=cfg_literal)
  assert_eq(r3.args, [])
  json_inspect(r3.options, content={ "noTag": true, "tag": "next" })

  let cfg_dash = @mri.ParseConfig::new(booleans=["verbose"], strings=["output"])
  let r4 = @mri.parse(["--output", "-", "--verbose", "-"], config=cfg_dash)
  assert_eq(r4.args, ["-"])
  json_inspect(r4.options, content={ "output": "-", "verbose": true })
}

///|
test "mri/valid/negative numeric literals default off and opt-in via allow_negative_numbers" {
  // Default (allow_negative_numbers=false) matches upstream mri: `-1` is treated as a short flag
  let r_default = @mri.parse(["-c", "-1", "--cache=-1"])
  assert_eq(r_default.args, [])
  json_inspect(r_default.options, content={
    "c": true,
    "1": true,
    "cache": "-1",
  })

  // Opt-in (allow_negative_numbers=true): non-boolean short, long, and grouped short flags consume negative numeric literals
  let cfg_neg = @mri.ParseConfig::new(allow_negative_numbers=true)
  let r1 = @mri.parse(
    [
      "-c", "-1", "--cache", "-42", "-n", "-3.5", "--offset", "-0.25", "-ab", "-7",
      "-p", "8080",
    ],
    config=cfg_neg,
  )
  assert_eq(r1.args, [])
  json_inspect(r1.options, content={
    "c": "-1",
    "cache": "-42",
    "n": "-3.5",
    "offset": "-0.25",
    "a": true,
    "b": "-7",
    "p": "8080",
  })

  // With coerce_numbers=true, safe negative numbers coerce to Json::Number while leading zeros remain String
  let cfg_coerce = @mri.ParseConfig::new(
    coerce_numbers=true,
    allow_negative_numbers=true,
  )
  let r2 = @mri.parse(
    ["-c", "-1", "--rate", "-3.14", "--code", "-007"],
    config=cfg_coerce,
  )
  assert_eq(r2.args, [])
  json_inspect(r2.options, content={ "c": -1, "rate": -3.14, "code": "-007" })

  // Boolean flags (including via alias and last char of short group) do NOT consume negative numbers even when enabled
  let cfg_bool = @mri.ParseConfig::new(
    alias_map={ "v": ["verbose"] },
    booleans=["verbose", "b"],
    allow_negative_numbers=true,
  )
  let r3 = @mri.parse(
    ["-v", "-1", "--verbose", "-2", "-ab", "-3"],
    config=cfg_bool,
  )
  assert_eq(r3.args, [])
  json_inspect(r3.options, content={
    "v": true,
    "1": true,
    "verbose": true,
    "2": true,
    "a": true,
    "b": true,
    "3": true,
  })

  // Malformed negative tokens are not consumed as negative numeric literals
  let r4 = @mri.parse(
    ["-x", "-y", "--opt", "--1", "--trail", "-1.", "--lead", "-.5"],
    config=cfg_neg,
  )
  assert_eq(r4.args, [])
  json_inspect(r4.options, content={
    "x": true,
    "y": true,
    "opt": true,
    "1": [true, true],
    "trail": true,
    ".": [true, true],
    "lead": true,
    "5": true,
  })
}
