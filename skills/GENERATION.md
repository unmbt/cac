# Skills Generation Information

This document records how the `unmbt-cac` skill was authored and how to keep it synchronized with the repository contracts, docs, and examples.

## Generation Details

**Source material:**

- Public docs: `/README.mbt.md`
- Formal contracts & generated interfaces:
  - `/cac_spec.mbt` & `/pkg.generated.mbti`
  - `/mri/mri_spec.mbt` & `/mri/pkg.generated.mbti`
- Architecture & SDD docs: `/docs/DESIGN.md`, `/docs/SDD.md`
- Canonical examples: `/examples/basic/`, `/examples/subcommands/`, `/examples/json_match/`
- Black-box spec tests: `/cac_valid_test.mbt`, `/cac_invalid_test.mbt`, `/cac_help_test.mbt`, `/mri/mri_valid_test.mbt`, `/mri/mri_invalid_test.mbt`

**Generation date**: 2026-11-23

## Structure

```text
skills/
├── GENERATION.md
└── unmbt-cac/
    ├── README.md
    ├── SKILL.md
    └── references/
        ├── async-and-testing.md
        ├── basic-usage.md
        ├── default-command.md
        ├── dot-nested-options.md
        ├── help-and-version.md
        ├── json-match-and-decode.md
        ├── mri-standalone.md
        ├── negated-option.md
        └── sub-commands.md
```

## Source-to-Reference Mapping

| Source | Skill reference |
| --- | --- |
| `examples/basic/main.mbt` | `skills/unmbt-cac/references/basic-usage.md` |
| `examples/subcommands/main.mbt` | `skills/unmbt-cac/references/sub-commands.md` |
| `examples/json_match/main.mbt` | `skills/unmbt-cac/references/json-match-and-decode.md` |
| `cac_valid_test.mbt` (default commands) | `skills/unmbt-cac/references/default-command.md` |
| `cac_valid_test.mbt` (negated options) | `skills/unmbt-cac/references/negated-option.md` |
| `cac_valid_test.mbt` (dot-nested & array types) | `skills/unmbt-cac/references/dot-nested-options.md` |
| `cac_help_test.mbt` | `skills/unmbt-cac/references/help-and-version.md` |
| `README.mbt.md` (`parse(run=false)` & async) | `skills/unmbt-cac/references/async-and-testing.md` |
| `mri/mri_spec.mbt` & `mri/mri_valid_test.mbt` | `skills/unmbt-cac/references/mri-standalone.md` |

## How to Update Skills

Whenever `cac_spec.mbt`, `mri/mri_spec.mbt`, `pkg.generated.mbti`, `docs/SDD.md`, `README.mbt.md`, or `examples/` change:

1. Review the diff in `pkg.generated.mbti`, `mri/pkg.generated.mbti`, `docs/SDD.md`, and `examples/`.
2. Update `skills/unmbt-cac/SKILL.md` if public API signatures, option types, error variants, or core parsing invariants changed.
3. Update or add the corresponding scenario file under `skills/unmbt-cac/references/` and keep the `Scenario References` table in `SKILL.md` and the mapping table above in sync.
4. Ensure all MoonBit snippets follow current MoonBit syntax (`#derive(...)`, arrow closures `ctx => ...` for `raise` callbacks, `try ... catch ... noraise`, and `moon.pkg` imports).

## Style Guidelines

- Keep `SKILL.md` focused on decision rules, DSL grammar, MoonBit-specific idioms, error handling, and the verified public API surface.
- Keep reference files concise and scenario-specific: one runnable/idiomatic MoonBit pattern plus only the notes needed to apply it safely.
- Never invent APIs not present in `pkg.generated.mbti` or `mri/pkg.generated.mbti`.
