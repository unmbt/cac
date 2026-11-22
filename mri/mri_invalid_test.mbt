///|
test "mri/invalid/dot path conflict scalar to object" {
  let cfg = @mri.ParseConfig::new(expand_dot_paths=true)
  try @mri.parse(["--a=1", "--a.b=2"], config=cfg) catch {
    @mri.MriError::DotPathConflict(_) => ()
  } noraise {
    v => fail("Expected DotPathConflict, got \{v.to_json().stringify()}")
  }
}

///|
test "mri/invalid/set_dot_prop conflict object to array" {
  let target : Map[String, Json] = { "a": Json::string("scalar") }
  try @mri.set_dot_prop(target, ["a", "0"], Json::string("x")) catch {
    @mri.MriError::DotPathConflict(_) => ()
  } noraise {
    _ => fail("Expected DotPathConflict")
  }
}
