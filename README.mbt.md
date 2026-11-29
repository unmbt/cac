<a id="top"></a>

<div align="center">

# 🧭 unmbt/cac

**声明即契约，链式而自洽，命令行解析本该如此轻盈。**
*Declarative by design, chainable by nature — CLI parsing, kept effortlessly light.*

零第三方依赖的 [MoonBit](https://www.moonbitlang.com) 声明式 CLI 框架与 `mri` 参数分词器
A zero-dependency, declarative CLI framework & `mri` argument parser for MoonBit

<br/>

![MoonBit](https://img.shields.io/badge/MoonBit-Native%20%7C%20Wasm%20%7C%20Wasm--GC%20%7C%20JS-3B82F6?style=flat-square)
![Dependencies](https://img.shields.io/badge/dependencies-zero-2EA44F?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-8A7FBA?style=flat-square)
![Inspired by](https://img.shields.io/badge/inspired%20by-cac%20%26%20mri-F59E0B?style=flat-square)

[中文](#-中文) · [English](#-english) · [设计文档 Design](docs/DESIGN.md) · [规格说明 SDD](docs/SDD.md) · [Agent Skill](skills/unmbt-cac/SKILL.md)

</div>

---

<a id="-中文"></a>

## 🇨🇳 中文

### 缘起

命令行接口是开发者工具的第一张面孔。它不该被层层嵌套的样板结构体拖慢节奏，也不该在解析阶段悄悄调用 `exit()` 而难以测试。
**`unmbt/cac`** 汲取 [cac](https://github.com/cacjs/cac) 与 [mri](https://github.com/lukeed/mri) 的极简哲学，以 MoonBit 原生风格重写：用一行清晰可读的 DSL 描述命令与选项，把解析结果落为原生的 `Json` 与强类型 `Context`，并彻底隔离副作用——无论是在 `async fn main` 还是单元测试中，都能从容掌控每一次解析。

它已在 [`moon-bump`](https://github.com/unmbt/moon-bump)、[`moon-taze`](https://github.com/unmbt/moon-taze) 与 [`moonset`](https://github.com/unmbt/moonset) 等真实工具中经受检验。

### 核心理念

| | 原则 | 释义 |
|:-:|---|---|
| 🪶 | **零第三方依赖** | 仅依赖 `moonbitlang/core`，编译轻量，开箱即用。 |
| 🌐 | **全后端一致** | 原生支持 Native、Wasm、Wasm-GC 与 JavaScript 目标，无平台假设。 |
| 🧱 | **两层解耦架构** | 上层 `unmbt/cac` 负责命令路由、校验与帮助生成；下层 `unmbt/cac/mri` 可作为独立分词器单独引入。 |
| 🧬 | **原生 `Json` 选项模型** | 解析选项直接承载为 MoonBit `Json`，支持模式匹配、点路径嵌套（`--env.PORT=3000`）、`#derive(FromJson)` 解码与类型化 getter。 |
| 🧪 | **纯解析、零暗箱** | 永不隐式调用 `exit()`；错误通过结构化 `CacError` 抛出；`parse(argv~, run=false)` 天生适配 `async fn main` 与单元测试。 |

### 安装

使用 MoonBit 包管理器添加到项目：

```bash
moon add unmbt/cac
```

在 `moon.pkg` 中按需引入：

```moonbit
import {
  "unmbt/cac",
  // 若仅需底层 argv 分词器，也可单独引入：
  // "unmbt/cac/mri",
}
```

#### 🤖 AI Agent Skill

本仓库内置了符合 Agent Skills 规范的 [`skills/unmbt-cac`](skills/unmbt-cac/SKILL.md)，可一键安装到编码 Agent（Antigravity、Claude Code、Cursor、Codex 等）以辅助编写地道、无坑的 `unmbt/cac` 代码：

```bash
npx skills add unmbt/cac
```

### 快速上手

#### 1. 子命令、别名与链式选项

```mbt check
///|
test "快速上手：子命令与链式选项" {
  let cli = @cac.new(name="my-cli")
  cli.option("--config <path>", "配置文件路径") |> ignore

  let mut summary = ""
  cli
  .command("rm <dir> [...otherDirs]", description="删除目录")
  .alias_name("remove")
  .option("-r, --recursive", "递归删除")
  .option("--force", "强制删除", default=Json::boolean(false))
  .action(ctx => {
    let dir = ctx.require_arg("dir")
    let others = ctx.rest()
    let recursive = ctx.bool("recursive")
    summary = "\{dir}|\{others.join(",")}|r=\{recursive}"
  })
  |> ignore

  ignore(cli.help().version("0.1.0").parse(argv=["rm", "./dist", "tmp", "-r"]))
  assert_eq(summary, "./dist|tmp|r=true")
}
```

#### 2. 原生 `Json` 模式匹配与 `#derive(FromJson)` 解码

```mbt check
///|
#derive(Eq, Debug, FromJson)
struct BundleOpts {
  minify : Bool
  target : String
}

///|
test "原生 Json 模式匹配与 FromJson 解码" {
  let cli = @cac.new(name="bundler")
  cli
  .command("build", description="构建项目")
  .option("--no-minify", "关闭代码压缩")
  .option("--target <t>", "构建目标", default=Json::string("wasm"))
  |> ignore

  match cli.parse(argv=["build", "--target", "native"], run=false) {
    Matched(ctx) => {
      match ctx.options {
        { "minify": True, "target": String(t), .. } => assert_eq(t, "native")
        _ => fail("unexpected options")
      }
      let opts : BundleOpts = ctx.decode()
      assert_eq(opts, { minify: true, target: "native", })
    }
    _ => fail("expected Matched")
  }
}
```

#### 3. 搭配 `async fn main` 使用

因为 `unmbt/cac` 100% 同步且无副作用，异步 CLI 只需传入 `run=false`，即可按 `ParseOutcome` 清晰分派：

```mbt nocheck
///|
async fn main {
  let cli = @cac.new(name="fetcher")
  cli.command("get <url>", description="抓取指定 URL") |> ignore
  cli.help().version("0.1.0", custom_flags="-V, --version") |> ignore

  match cli.parse(run=false) {
    Help(text) | Version(text) => println(text)
    Matched(ctx) =>
      match ctx.command_name {
        "get" => fetch_url(ctx.require_arg("url")) // 你的 async 函数
        _ => ()
      }
  }
}
```

#### 4. 独立使用 `unmbt/cac/mri`

如果只需要轻量级 `argv` 分词、短参数合并（`-abc`）、`--no-*` 取反、`--` 透传与点路径嵌套对象，可直接引入 `"unmbt/cac/mri"`：

```mbt nocheck
///|
let parsed = @mri.parse(
  ["build", "-rf", "--env.PORT=3000", "--", "moon", "test"],
  config=@mri.ParseConfig::new(booleans=["r", "f"], expand_dot_paths=true),
)
// parsed.args     => ["build"]
// parsed.raw_rest => ["moon", "test"]
// parsed.options  => { "r": true, "f": true, "env": { "PORT": "3000" } }
```

### 解析流水线

```mermaid
flowchart LR
  A["📥 argv<br/>命令行参数"] --> B["🔤 mri 分词<br/>短参组合 · 取反 · 点路径"]
  B --> C["🧭 命令匹配<br/>子命令 / 别名 / 默认命令"]
  C --> D{"Help / Version?"}
  D -- 是 --> E["📄 返回 Help / Version<br/>纯字符串输出"]
  D -- 否 --> F["🛡️ 严格校验 & 类型转换<br/>未知选项 · 缺值 · 位置参数"]
  F --> G["📦 Context / Json<br/>decode · 模式匹配 · action"]
```

### 与 `moonbitlang/core/argparse` 对比

MoonBit 标准库提供了 `clap` 风格的 `moonbitlang/core/argparse`。`unmbt/cac` 与之互补，侧重声明式简洁度、JSON 表达力与 Node/Vite 风格的现代 CLI 体验：

| 维度 | `unmbt/cac` | `moonbitlang/core/argparse` |
|---|---|---|
| **定义风格** | 链式字符串 DSL（`.command("rm <dir> [...rest]")`、`.option("-p, --port <n>", ...)`） | 结构体数组构建器（`Command(flags=[FlagArg(...)], options=[OptionArg(...)])`） |
| **选项值与类型化** | 原生 `Json` + 模式匹配 + `#derive(FromJson)`（`ctx.decode()`）+ 类型化 getter（`string`/`int`/`double`/`bool`/`strings`） | `Map[String, Array[String]]` 与 `Map[String, Bool]`（需手动转换字符串） |
| **可选值选项** | 原生 `[value]` 语法（如 `--retry [n]`：裸传 `--retry` 为 `true`，传 `--retry 3` 为 `"3"`） | 需拆分为独立 flag/option 定义 |
| **点路径嵌套对象** | 内置支持（`--env.PORT=3000` → `{ "env": { "PORT": "3000" } }`） | 不内置 |
| **取反与配对选项** | 自动 `--no-*` 取反，并支持 `negate=false` 与带值选项安全共存（如 `--tag <v>` + `--no-tag`） | 仅布尔 `FlagArg` 支持 `negatable=true` |
| **子命令覆盖与帮助定制** | 子命令可覆盖全局选项（如 `--version <ver>`）、附带 `.example(...)`、通过回调自定义帮助分区 | 标准子命令与固定帮助模板 |
| **独立底层分词器** | 提供独立包 `unmbt/cac/mri`（`--` 透传、短参合并、camelCase、点路径） | 与 `Command` 强耦合 |
| **强约束 Schema** | 轻量校验（`UnknownOption`、`MissingOptionValue`、`MissingRequiredArgs`、`UnusedArgs`） | 支持 `ArgGroup`、`requires`、`conflicts_with`、`env` 回退、`FlagAction::Count` |

> [!TIP]
> **如何选择？**
> - 选择 **`unmbt/cac`**：希望用最少的样板写出 `cac` / `mri` 风格的现代化 CLI，需要 `Json` 模式匹配、`FromJson` 解码、可选值选项（`--flag [val]`）、点路径配置覆盖、`--tag <v>` 与 `--no-tag` 共存，或想单独复用 `mri` 分词器。
> - 选择 **`moonbitlang/core/argparse`**：希望严格零外部依赖，或重度依赖 `clap` 式的 `ArgGroup` / `conflicts_with` / `requires` / 环境变量自动绑定。

### DSL 与 API 速查

| 语法 / API | 含义 | 示例 |
|---|---|---|
| `<arg>` / `[arg]` | 必填 / 可选位置参数 | `deploy <env> [region]` |
| `<...args>` / `[...args]` | 必填 / 可选可变长参数（须在末尾） | `rm <dir> [...otherDirs]` |
| `""` 或 `.alias_name("!")` | 默认命令（未命中子命令时执行） | `cli.command("[...files]")` |
| `-p, --port <port>` | 必填值选项（缺值抛出 `MissingOptionValue`） | `--port 8080` |
| `--retry [times]` | 可选值选项（裸传为 `true`，带值为值） | `--retry` / `--retry 3` |
| `--no-minify` | 取反布尔选项（默认 `true`，传入变 `false`） | `ctx.bool("minify")` |
| `--no-tag` + `negate=false` | 字面布尔选项（可与 `--tag <v>` 共存） | `ctx.bool("noTag")` |
| `ctx.string / int / bool / strings / decode` | 类型化读取或 `FromJson` 解码 | `let cfg : Cfg = ctx.decode()` |
| `CacError` | 结构化错误枚举 | `InvalidDsl` · `UnknownOption` · `MissingOptionValue` · `MissingRequiredArgs` · `UnusedArgs` · `DotPathConflict` · `ActionError` |

### 架构

```text
cac/
├─ cac.mbt / command.mbt / option.mbt   顶层构建器、两阶段解析与校验
├─ dsl.mbt / context.mbt / help.mbt     命令/选项 DSL 解析、Context 绑定与帮助渲染
├─ runtime.mbt                          跨后端 argv 与程序名读取
├─ mri/                                 独立零依赖底层分词器（unmbt/cac/mri）
├─ examples/                            可运行示例（basic · subcommands · json_match）
├─ docs/                                架构设计（DESIGN.md）与 SDD 规格（SDD.md）
└─ skills/unmbt-cac/                    面向 AI 编码 Agent 的 Skill 与参考手册
```

### 示例与文档

- 架构与设计原则：[docs/DESIGN.md](docs/DESIGN.md)
- 形式化 SDD 规格与错误矩阵：[docs/SDD.md](docs/SDD.md)
- 可运行示例：[examples/basic](examples/basic) · [examples/subcommands](examples/subcommands) · [examples/json_match](examples/json_match)
- Agent Skill：[skills/unmbt-cac/SKILL.md](skills/unmbt-cac/SKILL.md)

### 参与开发

```bash
moon check              # 类型检查
moon test               # 运行测试（含 README 文档测试）
moon info && moon fmt   # 更新接口并格式化
```

欢迎通过 Issue 与 Pull Request 共建。

### 许可

以 [MIT](LICENSE) 协议开源。

<div align="right"><a href="#top">↑ 回到顶部</a></div>

---

<a id="-english"></a>

## 🇬🇧 English

### Genesis

A CLI is the first surface your users touch. Defining it should not require wading through nested boilerplate structs, and parsing arguments should never secretly call `exit()` behind your back.
**`unmbt/cac`** brings the quiet simplicity of [cac](https://github.com/cacjs/cac) and [mri](https://github.com/lukeed/mri) to MoonBit: describe commands and options in a readable chainable DSL, inspect results as native `Json` or typed `Context` accessors, and keep side effects completely isolated — making both `async fn main` and unit testing effortless.

Battle-tested across [`moon-bump`](https://github.com/unmbt/moon-bump), [`moon-taze`](https://github.com/unmbt/moon-taze), and [`moonset`](https://github.com/unmbt/moonset).

### Philosophy

| | Principle | In essence |
|:-:|---|---|
| 🪶 | **Zero third-party deps** | Depends solely on `moonbitlang/core` — fast builds, minimal footprint. |
| 🌐 | **Cross-backend ready** | Runs uniformly on Native, Wasm, Wasm-GC, and JavaScript targets. |
| 🧱 | **Two-layer architecture** | High-level `unmbt/cac` for routing, validation & help; standalone `unmbt/cac/mri` for raw tokenization. |
| 🧬 | **Native `Json` options** | Supports MoonBit `Json` pattern matching, dot-nested objects (`--env.PORT=3000`), `#derive(FromJson)` decoding, and typed getters. |
| 🧪 | **Pure & side-effect-isolated** | Never calls `exit()`; raises structured `CacError`; `parse(argv~, run=false)` pairs naturally with `async fn main` and unit tests. |

### Installation

Add `unmbt/cac` to your MoonBit project:

```bash
moon add unmbt/cac
```

Then import it in `moon.pkg`:

```moonbit
import {
  "unmbt/cac",
  // Or import the low-level tokenizer standalone:
  // "unmbt/cac/mri",
}
```

#### 🤖 AI Agent Skill

This repository ships an Agent Skills compatible skill at [`skills/unmbt-cac`](skills/unmbt-cac/SKILL.md) for AI coding agents (Antigravity, Claude Code, Cursor, Codex, etc.):

```bash
npx skills add unmbt/cac
```

### Quick Start

#### 1. Subcommands, Aliases & Chainable Options

```mbt check
///|
test "quick start subcommand" {
  let cli = @cac.new(name="my-cli")
  cli.option("--config <path>", "Path to config file") |> ignore

  let mut summary = ""
  cli
  .command("rm <dir> [...otherDirs]", description="Remove a directory")
  .alias_name("remove")
  .option("-r, --recursive", "Remove recursively")
  .option("--force", "Force removal", default=Json::boolean(false))
  .action(ctx => {
    let dir = ctx.require_arg("dir")
    let others = ctx.rest()
    let recursive = ctx.bool("recursive")
    summary = "\{dir}|\{others.join(",")}|r=\{recursive}"
  })
  |> ignore

  ignore(cli.help().version("0.1.0").parse(argv=["rm", "./dist", "tmp", "-r"]))
  assert_eq(summary, "./dist|tmp|r=true")
}
```

#### 2. Native `Json` Pattern Matching & `#derive(FromJson)` Decoding

```mbt check
///|
#derive(Eq, Debug, FromJson)
struct BuildOpts {
  minify : Bool
  target : String
}

///|
test "json pattern matching and decode" {
  let cli = @cac.new(name="bundler")
  cli
  .command("build", description="Build project")
  .option("--no-minify", "Disable minification")
  .option("--target <t>", "Build target", default=Json::string("wasm"))
  |> ignore

  match cli.parse(argv=["build", "--target", "native"], run=false) {
    Matched(ctx) => {
      match ctx.options {
        { "minify": True, "target": String(t), .. } => assert_eq(t, "native")
        _ => fail("unexpected options")
      }
      let opts : BuildOpts = ctx.decode()
      assert_eq(opts, { minify: true, target: "native", })
    }
    _ => fail("expected Matched")
  }
}
```

#### 3. Using with `async fn main`

Because `unmbt/cac` is 100% synchronous and side-effect-free, async CLIs simply parse with `run=false` and dispatch cleanly:

```mbt nocheck
///|
async fn main {
  let cli = @cac.new(name="fetcher")
  cli.command("get <url>", description="Fetch a URL") |> ignore
  cli.help().version("0.1.0", custom_flags="-V, --version") |> ignore

  match cli.parse(run=false) {
    Help(text) | Version(text) => println(text)
    Matched(ctx) =>
      match ctx.command_name {
        "get" => fetch_url(ctx.require_arg("url")) // your async fn
        _ => ()
      }
  }
}
```

#### 4. Standalone `unmbt/cac/mri`

If you only need low-level `argv` tokenization, short-flag grouping (`-rf`), `--no-*` negation, `--` passthrough, and dot-nested JSON paths, import `"unmbt/cac/mri"` directly:

```mbt nocheck
///|
let parsed = @mri.parse(
  ["build", "-rf", "--env.PORT=3000", "--", "moon", "test"],
  config=@mri.ParseConfig::new(booleans=["r", "f"], expand_dot_paths=true),
)
// parsed.args     => ["build"]
// parsed.raw_rest => ["moon", "test"]
// parsed.options  => { "r": true, "f": true, "env": { "PORT": "3000" } }
```

### Parsing Pipeline

```mermaid
flowchart LR
  A["📥 argv<br/>raw CLI args"] --> B["🔤 mri tokenize<br/>grouping · negation · dot-paths"]
  B --> C["🧭 Command match<br/>subcommand / alias / default"]
  C --> D{"Help / Version?"}
  D -- yes --> E["📄 Help / Version<br/>pure string outcome"]
  D -- no --> F["🛡️ Validate & coerce<br/>unknown · missing · args"]
  F --> G["📦 Context / Json<br/>decode · match · action"]
```

### Why `unmbt/cac` vs `moonbitlang/core/argparse`

MoonBit's standard library ships `moonbitlang/core/argparse` (a `clap`-style schema parser). `unmbt/cac` complements it with a lighter, `cac`/`mri`-inspired developer experience:

| Feature | `unmbt/cac` | `moonbitlang/core/argparse` |
|---|---|---|
| **Definition style** | Concise chainable DSL (`.command("rm <dir> [...rest]")`, `.option("-p, --port <n>", ...)`) | Struct-array builders (`Command(flags=[FlagArg(...)], options=[OptionArg(...)])`) |
| **Option values & typing** | Native `Json` + pattern matching + `#derive(FromJson)` (`ctx.decode()`) + typed getters (`string`/`int`/`double`/`bool`/`strings`) | `Map[String, Array[String]]` and `Map[String, Bool]` (manual string conversion) |
| **Optional-value flags** | Native `[value]` syntax (e.g. `--retry [n]`: bare `--retry` → `true`, `--retry 3` → `"3"`) | Separate flag/option definitions required |
| **Dot-nested options** | Built-in (`--env.PORT=3000` → `{ "env": { "PORT": "3000" } }`) | Not built-in |
| **Negated & paired flags** | Automatic `--no-*` negation plus `negate=false` coexistence with valued options (`--tag <v>` + `--no-tag`) | `negatable=true` on boolean `FlagArg` |
| **Shadowing & help customization** | Subcommands can shadow global options (e.g. `--version <ver>`), attach `.example(...)`, and customize help sections via callback | Standard subcommands & fixed help layout |
| **Low-level tokenizer** | Standalone `unmbt/cac/mri` package (`--` passthrough, short-flag grouping, camelCase, dot-paths) | Coupled to `Command` schema |
| **Strict schema constraints** | Lightweight validation (`UnknownOption`, `MissingOptionValue`, `MissingRequiredArgs`, `UnusedArgs`) | `ArgGroup`, `requires`, `conflicts_with`, `env` binding, `FlagAction::Count` |

> [!TIP]
> **Which should you pick?**
> - Choose **`unmbt/cac`** for concise, expressive CLIs in the spirit of `cac` / `mri`, when you want `Json` pattern matching, `FromJson` decoding, optional-value flags (`--flag [val]`), dot-nested overrides (`--env.PORT=3000`), paired `--tag <v>` + `--no-tag`, or standalone `mri` tokenization.
> - Choose **`moonbitlang/core/argparse`** when you need strictly zero external dependencies or rely on `clap`-style `ArgGroup` / `conflicts_with` / `requires` / environment-variable fallback.

### DSL & API Quick Reference

| Syntax / API | Meaning | Example |
|---|---|---|
| `<arg>` / `[arg]` | Required / optional positional arg | `deploy <env> [region]` |
| `<...args>` / `[...args]` | Required / optional variadic arg (must be last) | `rm <dir> [...otherDirs]` |
| `""` or `.alias_name("!")` | Default command (runs when no subcommand matches) | `cli.command("[...files]")` |
| `-p, --port <port>` | Required-value option (`MissingOptionValue` if omitted) | `--port 8080` |
| `--retry [times]` | Optional-value option (`true` when bare, value when passed) | `--retry` / `--retry 3` |
| `--no-minify` | Negated boolean option (defaults to `true`, `false` when passed) | `ctx.bool("minify")` |
| `--no-tag` + `negate=false` | Literal boolean flag (coexists with `--tag <v>`) | `ctx.bool("noTag")` |
| `ctx.string / int / bool / strings / decode` | Typed getters or `FromJson` decoding | `let cfg : Cfg = ctx.decode()` |
| `CacError` | Structured error enum | `InvalidDsl` · `UnknownOption` · `MissingOptionValue` · `MissingRequiredArgs` · `UnusedArgs` · `DotPathConflict` · `ActionError` |

### Architecture

```text
cac/
├─ cac.mbt / command.mbt / option.mbt   top-level builder, 2-stage parsing & validation
├─ dsl.mbt / context.mbt / help.mbt     command/option DSL, Context binding & help renderer
├─ runtime.mbt                          cross-backend argv & program name detection
├─ mri/                                 standalone zero-dependency tokenizer (unmbt/cac/mri)
├─ examples/                            runnable examples (basic · subcommands · json_match)
├─ docs/                                architecture (DESIGN.md) & formal spec (SDD.md)
└─ skills/unmbt-cac/                    Agent Skill & reference guides for AI coding agents
```

### Examples & Documentation

- Architecture & design rationale: [docs/DESIGN.md](docs/DESIGN.md)
- Formal SDD specification & error matrix: [docs/SDD.md](docs/SDD.md)
- Runnable examples: [examples/basic](examples/basic) · [examples/subcommands](examples/subcommands) · [examples/json_match](examples/json_match)
- Agent Skill: [skills/unmbt-cac/SKILL.md](skills/unmbt-cac/SKILL.md)

### Contributing

```bash
moon check              # type-check
moon test               # run all tests (including README doc-tests)
moon info && moon fmt   # refresh interfaces and format
```

Issues and pull requests are warmly welcome.

### License

Released under the [MIT](LICENSE).

<div align="center">

<br/>

*命令清晰，参数自明；轻舟已过，无冗无赘。*
*Clear commands, honest options — light by design.*

<a href="#top">↑ Back to top</a>

</div>
