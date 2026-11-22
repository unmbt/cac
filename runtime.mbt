///|
fn get_file_name(input : String) -> String {
  let chars = input.to_array()
  let mut last_sep = -1
  for i in 0..<chars.length() {
    if chars[i] == '/' || chars[i] == '\\' {
      last_sep = i
    }
  }
  if last_sep < 0 {
    input
  } else if last_sep + 1 >= chars.length() {
    ""
  } else {
    input[last_sep + 1:].to_owned()
  }
}

///|
#cfg(target="js")
fn runtime_argv_and_name() -> (String?, Array[String]) {
  let all = @env.args()
  let name = if all.length() > 1 { Some(get_file_name(all[1])) } else { None }
  let user_args : Array[String] = []
  if all.length() > 2 {
    for i in 2..<all.length() {
      user_args.push(all[i])
    }
  }
  (name, user_args)
}

///|
#cfg(not(target="js"))
fn runtime_argv_and_name() -> (String?, Array[String]) {
  let all = @env.args()
  let name = if all.length() > 0 { Some(get_file_name(all[0])) } else { None }
  let user_args : Array[String] = []
  if all.length() > 1 {
    for i in 1..<all.length() {
      user_args.push(all[i])
    }
  }
  (name, user_args)
}
