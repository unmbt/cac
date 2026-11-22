# Standalone `unmbt/cac/mri`

Import `"unmbt/cac/mri"` directly when you only need low-level argv tokenization without command routing or help generation.

`moon.pkg`:
```text
import {
  "unmbt/cac/mri",
}
```

Usage:
```moonbit
test "standalone mri parsing" {
  let cfg = @mri.ParseConfig::new(
    alias_map={ "r": ["recursive"], "p": ["port"] },
    booleans=["recursive"],
    strings=["id"],
    coerce_numbers=true,
    camel_case=true,
    expand_dot_paths=true,
  )

  let res = @mri.parse(
    ["dist", "-r", "-p", "8080", "--id", "00123", "--env.DEBUG", "--", "extra"],
    config=cfg,
  )

  assert_eq(res.args, ["dist"])
  assert_eq(res.raw_rest, ["extra"])
  // res.options has: r=true, recursive=true, p=8080, port=8080, id="00123", env={DEBUG: true}
}
```

- `coerce_numbers` defaults to `false`; even when `true`, leading-zero integers (`"00123"`) and keys in `strings` stay `Json::String`.
- `booleans` and `strings` propagate automatically across all aliases in `alias_map`.
- Conflicting dot-path writes (`--a=1 --a.b=2`) raise `MriError::DotPathConflict`.
- Helper functions `@mri.camelcase_option_name(name)` and `@mri.set_dot_prop(map, keys, val)` are also exported.
