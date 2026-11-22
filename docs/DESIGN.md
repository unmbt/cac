# `unmbt/cac` 架构设计与开发计划

> **定位**：面向 MoonBit 生态的极简、声明式、链式 API 命令行解析框架，灵感来自 JavaScript 生态的 [cac](https://github.com/cacjs/cac)（Command And Conquer）与 [mri](https://github.com/lukeed/mri)。
> **目标**：零外部依赖、全后端支持（Native / Wasm / JS）、保留 `cac` 几行代码写一个 CLI 的清爽体验，同时充分利用 MoonBit 的静态类型、错误处理与 `Json` 模式匹配优势。

---

## 一、与 `moonbitlang/core/argparse` 的区别与定位

`unmbt/cac` 不是要替代标准库的 `moonbitlang/core/argparse`，而是面向不同偏好与场景的互补选择：

| 对比维度 | `moonbitlang/core/argparse` | `unmbt/cac` |
| :--- | :--- | :--- |
| **设计灵感** | Rust `clap`（严谨、结构化、POSIX 规范导向） | JS `cac` + `mri`（极简、链式 DSL、现代前端工具链风格） |
| **定义方式** | 显式构造嵌套结构体：`Command` / `FlagArg` / `OptionArg` / `PositionArg` | **链式调用 + 字符串 DSL**：`cli.command("rm <dir> [...other]", ...).option("-r, --recursive", ...)` |
| **参数签名** | 通过 `ValueRange`、`short`、`long` 等字段显式声明 | 从字符串语法 `<必填>`、`[可选]`、`[...可变]`、`--no-xxx` 自动推导 |
| **执行模型** | 纯解析器：`parse()` 返回 `Matches`，调用方自行 `match` 分发 | 兼顾**纯解析**与**回调分发**：既支持 `.action(fn(ctx) { ... })`，也支持 `parse(run=false)` 手动分发 |
| **选项值模型** | `Map[String, Bool]` + `Map[String, Array[String]]`（纯字符串，需手动转换） | **`Json` 原生表示 + 强类型 Getter**：支持点号嵌套（`--env.PORT=3000`）、数组、自动类型推断、`FromJson` 解码 |
| **宽松度与扩展性** | 严格校验，未声明参数直接报错 | 原生支持 `allow_unknown_options()`、动态 `--no-flag` 取反、默认匿名命令 `""` |
| **Help 定制** | 自动生成标准 POSIX/clap 风格帮助文本 | 简洁现代的 `cac` 风格布局，支持自定义 `HelpSection` 回调和 `example()` |
| **适用场景** | 复杂多层级子命令（如 `git` / `moon`）、追求零心智迁移的严谨系统工具 | 中小型 CLI、开发工具/脚手架、习惯 Vite/Vitest/`cac` 风格的开发者 |

---

## 二、总体架构设计

采用**两层解耦架构**（与 JS 生态 `mri` + `cac` 一致），整体放在 `unmbt/cac` 模块下，仅依赖 `moonbitlang/core`：

```text
unmbt/cac/
├── moon.mod                  # name = "unmbt/cac", 零第三方依赖
├── moon.pkg                  # 根包配置，导出 CAC 核心 API
├── docs/
│   ├── DESIGN.md             # 架构设计文档
│   └── SDD.md                # SDD 正式契约与规范文档
├── mri/                      # [下层] 独立的轻量 argv 解析引擎（可单独作为 unmbt/cac/mri 使用）
│   ├── moon.pkg
│   ├── mri_spec.mbt          # SDD 公开契约（declare）
│   ├── types.mbt             # ParseConfig / ParsedArgv
│   ├── parser.mbt            # 核心状态机：短参数合并、--k=v、--no-x、点号嵌套、-- 截断
│   ├── dot_path.mbt          # a.b.c 路径写入 Json 对象与数组索引
│   ├── mri_valid_test.mbt    # 正常路径黑盒测试
│   └── mri_invalid_test.mbt  # 错误路径黑盒测试
├── cac_spec.mbt              # [契约层] 根包 SDD 公开契约（declare）
├── dsl.mbt                   # [语法层] 解析 "<req> [opt] [...rest]" 与 "-r, --recursive <dir>"
├── option.mbt                # OptionDef / OptionType / 默认值与取反规则
├── command.mbt               # Command / GlobalCommand 定义、匹配与校验逻辑
├── context.mbt               # Context / ParseOutcome：具名参数、强类型 getter、Json options
├── help.mbt                  # Help / Version 文本渲染器（支持自定义 sections 回调）
├── runtime.mbt               # 跨后端 @env.args() 读取与程序名提取
├── cac.mbt                   # CAC 主入口、链式 API、parse / run_matched_command
├── cac_valid_test.mbt        # 端到端正常路径黑盒测试
├── cac_invalid_test.mbt      # 端到端错误路径黑盒测试
├── cac_help_test.mbt         # Help / Version 快照测试
└── examples/                 # 示例项目（basic、subcommands、json_match）
```

### 数据流管道（Pipeline）

```text
raw argv: Array[String]
        │
        ▼
┌───────────────────────────────────────────┐
│ Stage 1: Command Resolution (粗解析/预匹配) │
│  校验暂存 DSL 错误；按各命令选项元信息预解析 │
│  提取第一个非 flag token，匹配子命令/别名    │
│  若未命中则回退到 Default Command (""/"!")  │
└───────────────────┬───────────────────────┘
                    │ 合并 Global Options + Matched Command Options
                    ▼
┌───────────────────────────────────────────┐
│ Stage 2: mri Argv Parsing (词法与结构解析)  │
│  按合并后的 Option 元信息（alias/bool/type） │
│  解析位置参数 args、选项 Json、-- 后的 rest  │
└───────────────────┬───────────────────────┘
                    │
                    ▼
┌───────────────────────────────────────────┐
│ Stage 3: Validation & Binding (校验与绑定)  │
│  • 检查 -h/--help、-v/--version 短路       │
│  • 校验未知选项（除非 allow_unknown_options）│
│  • 校验选项必填值（<val>）、必填与多余位置参 │
│  • 绑定具名位置参数与 variadic 参数到 Context│
└───────────────────┬───────────────────────┘
                    │
                    ▼
┌───────────────────────────────────────────┐
│ Stage 4: Output / Dispatch (输出或执行)     │
│  • 返回 ParseOutcome（Help/Version/Matched）│
│  • 若 run=true 且绑定了 action，则自动执行   │
└───────────────────────────────────────────┘
```

> **为什么需要 Stage 1 预匹配？**
> 这是 `cac` 的核心细节：不同子命令的同名 option 类型可能不同（例如 `build -p` 是布尔 flag，而 `serve -p <port>` 接收一个值）。必须先确定命中的命令，再把该命令的 option 元信息交给 `mri`，才能正确判断 `-p foo` 中的 `foo` 是选项值还是位置参数。

---

## 三、核心 API 预览

```moonbit
fn main {
  let cli = @cac.new(name="my-cli")

  // 全局选项
  cli.option("--config <path>", "Path to config file") |> ignore

  // 子命令定义（链式调用）
  cli
    .command("rm <dir> [...otherDirs]", description="Remove a directory")
    .alias_name("remove")
    .option("-r, --recursive", "Remove recursively")
    .option("--force", "Force removal", default=Json::boolean(false))
    .example("my-cli rm ./dist -r")
    .action(fn(ctx) {
      let dir = ctx.require_arg("dir")
      let others = ctx.rest()
      let recursive = ctx.bool("recursive")

      // 也可以直接对 ctx.options 做 MoonBit 原生 Json 模式匹配
      match ctx.options {
        { "recursive": True, "config": String(cfg), .. } =>
          println("rm -r \{dir} with config \{cfg}")
        _ => println("rm \{dir}, others=\{others}, recursive=\{recursive}")
      }
    })
    |> ignore

  cli
    .help()
    .version("0.1.0")
    .parse() catch {
      err => println(err.to_string())
    }
    |> ignore
}
```

---

## 四、关键设计取舍（Design Trade-offs）

1. **路线 A（自研 `mri` 解析器）**：不包装 `core/argparse`，自研轻量 `unmbt/cac/mri` 完整支持点号嵌套、camelCase、动态 `--no-xxx` 取反、宽松未知选项与 `--` 透传。
2. **统一 `Context` 回调签名**：`.action((Context) -> Unit raise)` 替代 JS 动态展开参数，配合 `ctx.arg()` / `ctx.require_arg()` / `ctx.rest()` 兼顾类型安全与 DSL 语义。
3. **`Json` 作为 `options` 底层表示**：原生支持 MoonBit `Json` 模式匹配、`@json.from_json` / `ctx.decode()` 强类型反序列化，以及点号嵌套对象与数组。
4. **非 `raise` 链式构造器 + `parse()` 延迟 DSL 校验**：保留 JS `cac` 流畅的链式书写体验，非法 DSL 统一在 `parse()` 入口抛出 `CacError::InvalidDsl`。
5. **副作用隔离与跨后端 `@env.args()`**：显式传入 `argv` 直接视为用户参数；省略 `argv` 时自动按 `#cfg(target="js")` / 非 JS 后端切片；`parse(run=false)` 零 I/O 副作用；永不内部调用 `exit()`。
6. **同步与异步解耦**：根包 100% 同步零依赖，`async fn main` 可通过 `cli.parse(run=false)` 拿到 `ParseOutcome` 后直接分发调用 `async fn`。
7. **安全数字策略**：默认 `coerce_numbers = false` 杜绝 `"00123"` 前导零与 `"1.0"` 精度丢失；`ctx.int()`/`ctx.double()` 兼容 `Json::Number` 与数字 `Json::String`，同时支持单选项 `OptionType` 与全局按需 `coerce_numbers=true`。

---

## 五、后续演进路线（Post-v0.1 Roadmap）

* **v0.2**：命令拼写纠错建议（编辑距离 Levenshtein，提示 `Did you mean "..."?`）；自定义事件监听/中间件钩子（`on_command`）。
* **v0.3**：Shell 自动补全脚本生成（bash / zsh / fish）；环境变量回退（`env="MY_TOKEN"`）。
* **v0.4**：独立适配包 `unmbt/cac_async`（直接支持 `.async_action(async fn(ctx) { ... })`）。
