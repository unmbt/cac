///|
fn camelcase_segment(input : String) -> String {
  let chars = input.to_array()
  let buf = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    let ch = chars[i]
    if ch == '-' && i > 0 && i + 1 < chars.length() {
      let prev = chars[i - 1]
      let next = chars[i + 1]
      if prev >= 'a' && prev <= 'z' && next >= 'a' && next <= 'z' {
        buf.write_char((next.to_int() - 32).unsafe_to_char())
        i += 2
        continue
      }
    }
    buf.write_char(ch)
    i += 1
  }
  buf.to_string()
}

///|
pub fn camelcase_option_name(name : String) -> String {
  match name.find(".") {
    None => camelcase_segment(name)
    Some(dot_idx) => {
      let head = name[:dot_idx].to_owned()
      let tail = name[dot_idx:].to_owned()
      camelcase_segment(head) + tail
    }
  }
}

///|
fn parse_array_index(key : String) -> Int32? {
  if key.is_empty() {
    return None
  }
  let mut n = 0
  for ch in key {
    if ch < '0' || ch > '9' {
      return None
    }
    n = n * 10 + (ch.to_int() - '0'.to_int())
  }
  Some(n)
}

///|
fn set_nested_value(
  container : Json,
  keys : Array[String],
  depth : Int32,
  value : Json,
  full_path : String,
) -> Json raise MriError {
  let key = keys[depth]
  let is_last = depth == keys.length() - 1
  match container {
    Object(map) => {
      if is_last {
        map[key] = value
        return Json::object(map)
      }
      let next_key = keys[depth + 1]
      let next_is_index = parse_array_index(next_key) is Some(_)
      let child = match map.get(key) {
        None | Some(Null) =>
          if next_is_index {
            Json::array([])
          } else {
            Json::empty_object()
          }
        Some(existing) => existing
      }
      let updated = set_nested_value(child, keys, depth + 1, value, full_path)
      map[key] = updated
      Json::object(map)
    }
    Array(arr) => {
      let idx = match parse_array_index(key) {
        Some(i) => i
        None => raise MriError::DotPathConflict(full_path)
      }
      while arr.length() <= idx {
        arr.push(Json::null())
      }
      if is_last {
        arr[idx] = value
        return Json::array(arr)
      }
      let next_key = keys[depth + 1]
      let next_is_index = parse_array_index(next_key) is Some(_)
      let child = match arr[idx] {
        Null =>
          if next_is_index {
            Json::array([])
          } else {
            Json::empty_object()
          }
        existing => existing
      }
      let updated = set_nested_value(child, keys, depth + 1, value, full_path)
      arr[idx] = updated
      Json::array(arr)
    }
    _ => raise MriError::DotPathConflict(full_path)
  }
}

///|
pub fn set_dot_prop(
  target : Map[String, Json],
  keys : Array[String],
  value : Json,
) -> Unit raise MriError {
  if keys.is_empty() {
    return
  }
  let full_path = keys.join(".")
  ignore(set_nested_value(Json::object(target), keys, 0, value, full_path))
}
