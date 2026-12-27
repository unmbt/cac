# Project Agents.md Guide

This is a [MoonBit](https://docs.moonbitlang.com) project implementing **`unmbt/cac`** (zero third-party dependencies, cross-backend CLI parser inspired by JS `cac` + `mri`).

You can browse and install extra skills here:
<https://github.com/moonbitlang/skills>

## Repository Layout

- `moon.mod`: Module metadata (`name = "unmbt/cac"`). Must remain zero third-party dependencies.
- `docs/`:
  - `docs/DESIGN.md`: Architecture, trade-offs, and roadmap.
  - `docs/SDD.md`: Formal Spec-Driven Development (SDD) contract, DSL grammar, pipeline invariants, and error matrix.
- `mri/`: Independent low-level argv parser package (`unmbt/cac/mri`).
  - `mri/mri_spec.mbt`: Formal `declare`-based public API contract.
  - `mri/mri_valid_test.mbt` & `mri/mri_invalid_test.mbt`: Black-box spec tests.
  - `mri/types.mbt`, `mri/dot_path.mbt`, `mri/parser.mbt`: Implementation files.
- Root package (`unmbt/cac`):
  - `cac_spec.mbt`: Formal `declare`-based public API contract.
  - `cac_valid_test.mbt`, `cac_invalid_test.mbt`, `cac_help_test.mbt`: Black-box spec & snapshot tests.
  - `dsl.mbt`, `option.mbt`, `command.mbt`, `context.mbt`, `help.mbt`, `runtime.mbt`, `cac.mbt`: Implementation files.
- `examples/`: Runnable example packages (`basic`, `subcommands`, `json_match`).
- `skills/`: Agent skill package (`skills/unmbt-cac/SKILL.md`, `skills/unmbt-cac/references/`, `skills/GENERATION.md`) for helping AI agents use `unmbt/cac` and `unmbt/cac/mri`.
- `cac/`: Read-only upstream TypeScript `cac` reference repository (contains no `moon.pkg`). **Do not modify or delete files inside `cac/`.**

## SDD (Spec-Driven Development) Workflow

This repository follows a strict contract-first SDD workflow:

1. **Contract first**: `mri/mri_spec.mbt` and `cac_spec.mbt` define the public API surface using MoonBit's `declare` keyword. Treat them as the authoritative API contract alongside `docs/SDD.md`.
2. **Test before implementation**: When adding or changing public behavior, update `docs/SDD.md`, the corresponding `*_spec.mbt`, and black-box tests (`*_valid_test.mbt` / `*_invalid_test.mbt` / `*_help_test.mbt`), then run `moon check` to verify the contract and tests type-check before editing implementation files.
3. **Implementation in separate cohesive files**: Implement `declare` symbols in dedicated files within the same package rather than adding bodies to `*_spec.mbt`.
4. **Keep docs & `.mbti` synced**: Any public API change must be reflected in `docs/SDD.md`, `*_spec.mbt`, and regenerated `pkg.generated.mbti` (`moon info`).

## Coding Convention

- MoonBit code is organized in block style; each top-level block is separated by `///|`, and block order is irrelevant.
- Prefer small, cohesive files grouped by responsibility.
- Try to keep deprecated blocks in a file called `deprecated.mbt` in each directory.
- Never call `@env.exit` inside library code; always raise structured `CacError` / `MriError` values.
- Keep ownership strictly acyclic (tree / DAG) for Native RC safety: never introduce parent-child bidirectional strong references (e.g., `Command` must never hold a back-reference to `CAC`; share leaf metadata structs like `SharedMeta` instead) and avoid closures that capture their owning container.
- Use `#cfg(target="js")` / `#cfg(not(target="js"))` for backend-specific runtime differences (e.g., `@env.args()` prefix slicing) so the library remains cross-backend compatible across Native, Wasm, Wasm-GC, and JS.

## Tooling & Verification

- `moon fmt` formats code properly.
- `moon ide` provides project navigation helpers like `doc`, `peek-def`, `outline`, and `find-references`. See `$moonbit-agent-guide` for details.
- `moon check --target all --warn-list +73` type-checks across all targets with strict warning checks.
- `moon test` runs all tests (including `README.mbt.md` `mbt check` blocks). Use `moon test --update` to refresh snapshot tests when output changes intentionally.
- `moon info && moon fmt` updates generated `.mbti` interface files and formats code. Always review `pkg.generated.mbti` and `mri/pkg.generated.mbti` diffs before finishing.
- Prefer `assert_eq` or `assert_true(pattern is Pattern(...))` for stable results, `json_inspect` for complex JSON structures, and `debug_inspect` (with `derive(Debug)`) for structured debugging snapshots rather than deriving `Show` for debugging.
- Run `moon coverage analyze > uncovered.log` to inspect uncovered branches.
