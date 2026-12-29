# `unmbt/cac` SDD规范文档

本文档定义 `unmbt/cac` 及其底层包 `unmbt/cac/mri` 的正式契约、语法规则、解析管道不变量、错误矩阵与 SDD 变更流程。编译器级类型契约见 [mri/mri_spec.mbt](../mri/mri_spec.mbt) 与 [cac_spec.mbt](../cac_spec.mbt)。

---

## 1. 包边界与依赖规范

| 包路径 | 角色 | 允许依赖 | 公开契约文件 |
| :--- | :--- | :--- | :--- |
| `unmbt/cac/mri` | 独立底层 argv 词法与点号路径解析器 | 仅 `moonbitlang/core`（`json`, `string`） | `mri/mri_spec.mbt` |
| `unmbt/cac` | 声明式链式 CLI 解析框架 | `moonbitlang/core`（`env`, `json`, `string`）+ `unmbt/cac/mri` | `cac_spec.mbt` |

- **零第三方依赖**：禁止在 `moon.mod` 中引入外部库。
- **全后端兼容**：所有库代码必须通过 `moon check --target all`（Native / Wasm / Wasm-GC / JS）。

---

## 2. `unmbt/cac/mri` 契约规范

### 2.1 词法解析规则

1. **停止解析标记 `--`**：
   - 遇到独立 token `"--"` 时停止 flag 扫描，其后所有参数原样进入 `ParsedArgv.raw_rest`。
2. **位置参数与负数选项值 (`allow_negative_numbers`)**：
   - 不以 `-` 开头，或仅为单字符 `"-"` 的 token，归入 `ParsedArgv.args`；对于非布尔选项，紧随其后的独立 `"-"`（如 `--output -`）允许作为该选项的值。
   - 默认 `allow_negative_numbers = false`（与上游 npm `mri` 保持一致）：除等号形式（`--cache=-1`、`-c=-1`）外，以 `-` 开头的下一个 token 不会作为选项值被消耗。
   - 当 `allow_negative_numbers = true` 时：对于非布尔选项，紧随其后的负数字面量（以 `-` 开头后接 ASCII 数字及可选单个 `.` 与数字，如 `"-1"`、`"-42"`、`"-3.14"`）允许作为该选项的值；布尔选项仍不会将负数字面量消耗为自身的值（独立 `"-"` 仍推回 `ParsedArgv.args`）。
3. **长选项 (`--name`)**：
   - `--foo` → 若下一个 token 存在且不以 `-` 开头（或为独立 `"-"`，或在 `allow_negative_numbers = true` 且 `foo` 非布尔选项时为负数字面量如 `"-1"`、`"-3.14"`），则消耗为值（除非 `foo` 为布尔选项）；否则值为 `true`。
   - `--foo=bar` → 值为 `"bar"`；`--foo=` → 值为 `""`（空字符串）。
   - `--no-foo` → 默认将 `foo` 设为 `false`（不消耗后续 token）；但当 `no-foo`（或其 camelCase 等价键 `noFoo`）显式列在 `booleans` 或 `strings` 中时，不作取反处理，按普通字面选项解析（如 `noFoo: true`），避免与同名 `--foo <val>` 冲突。
4. **短选项与短选项组合 (`-a`, `-abc`)**：
   - `-a` 等价于单字符选项 `a`。
   - `-abc` 拆分为 `a`、`b`、`c`：前 `n-1` 个（`a`, `b`）赋值为 `true`，仅最后一个（`c`）按与长选项相同的规则取值（支持 `-abc=val` 或 `-abc val`）。
5. **布尔选项值回退**：
   - 若选项在 `booleans` 中（或通过别名关联到 `booleans`）：
     - 显式 `=true` / `=false` 分别解析为 `true` / `false`。
     - 其他非布尔字符串值（如 `--flag foo` 中的 `foo`）**不消耗为选项值**，而是推回 `ParsedArgv.args`，同时该选项赋值为 `true`。
6. **重复选项合并**：
   - 同一选项键出现多次时自动合并为 `Json::Array`（2 次为 `[v1, v2]`，3 次及以上持续追加）。
7. **别名传递与双向同步**：
   - `alias_map` 中的任意别名组在解析前做双向闭包展开；`booleans` 与 `strings` 同步传播到组内全部别名；解析结束后将已赋值的键同步复制到其所有别名键。
8. **键名转换与点号嵌套**：
   - 当 `camel_case = true` 时，仅将第一个 `.` 之前的 kebab-case 转为 camelCase（例如 `clear-screen.foo-bar` → `clearScreen.foo-bar`）；同时 `alias_map`、`booleans` 与 `strings` 中的键和 CLI 传入的 kebab-case flag 均统一规范化后再匹配，确保 kebab-case 与 camelCase 行为一致。
   - 当 `expand_dot_paths = true` 时，含 `.` 的键按 `set_dot_prop` 写入嵌套 `Json::Object`；若下一段为非负整数索引（如 `list.0`、`list.1`），自动构造或扩展 `Json::Array`。
   - 若对标量值继续写入子路径（例如 `--a=1 --a.b=2`），抛出 `MriError::DotPathConflict`。
9. **安全数字转换 (`coerce_numbers`)**：
   - 默认 `coerce_numbers = false`：字符串原样保留为 `Json::String`。
   - 当 `coerce_numbers = true` 且键不在 `strings` 中时：仅对合法有限数字且**不含前导零整数**（如 `"007"`、`"+1"`、空串不转换；`"0"`、`"-0"`、`"0.5"`、`"42"`、`"-3.14"` 转换）转为 `Json::Number`。

---

## 3. `unmbt/cac` 契约规范

### 3.1 命令与选项 DSL 语法

#### 命令签名 DSL
格式：`<command_name> [<req> | [opt] | <...variadic> | [...variadic]]*`
- 命令名可为空 `""`（表示默认匿名命令），或以 `.alias_name("!")` / `.alias("!")` 标记默认命令。
- 合法约束（违反者在 `parse()` 入口抛出 `CacError::InvalidDsl`）：
  1. 括号必须成对闭合且不嵌套，内容不可为空（禁止 `<>`、`[]`、`<...>`、`[...]`、`<foo`、`foo]`）。
  2. 必填参数 `<req>` / `<...rest>` 不得出现在可选参数 `[opt]` / `[...rest]` 之后。
  3. 可变参数（`...`）最多只能出现 1 个，且必须位于参数列表末尾。
  4. 同一命令内位置参数名不得重复。

#### 选项签名 DSL
格式：`[-short, ]--long[.*] [<reqVal> | [optVal]]`
- 逗号 `,` 分隔多个短/长选项名，自动去除前导 `-`/`--` 及 `.*` 标记。
- 若选项名以 `no-` 开头且 `negate = true`（默认值）：标记 `negated = true`、去除 `no-` 前缀；若未显式提供 `default`，默认回填 `default = Json::boolean(true)`。当 `CAC::option` / `Command::option` 传入 `negate = false` 时，保留字面 `no*` 名称（如 `--no-tag` → `noTag`）且不自动回填 `default = true`，允许与 `--tag <val>` 安全共存。
- 选项名按长度升序排序，最长名称作为规范名 `name`，其余为别名。
- 括号语义：
  - 含 `<...>` → `required = Some(true)`，`is_boolean = false`（传递该选项时必须提供非布尔值，除非存在同名 `--no-xxx` 且用户显式传递 `--no-xxx`）。
  - 含 `[...]` → `required = Some(false)`，`is_boolean = false`（值可选）。
  - 无括号 → `required = None`，`is_boolean = true`。
- 合法约束（违反者在 `parse()` 入口抛出 `CacError::InvalidDsl`）：
  1. 选项名列表不可为空，且每个名称去除 `-`/`--` 与 `no-` 后不可为空。
  2. 若存在 `<` 或 `[`，括号必须成对闭合且内容非空。

### 3.2 四阶段解析管道不变量

1. **Stage 1（DSL 检查与命令预匹配）**：
   - 若全局选项、任意子命令或其选项存在暂存的 DSL 错误，立即 `raise CacError::InvalidDsl`。
   - 读取 `argv`：显式传入 `Some(args)` 直接作为用户参数；省略 `None` 时读取 `@env.args()`（JS 跳过前 2 项、非 JS 跳过前 1 项并自动提取程序名）。
   - 依次使用每个命令合并全局选项后的 `mri` 配置预解析 `argv`：若首个位置参数命中 `command.is_matched(name)`（仅匹配非空命令名或已注册别名；空命令名的默认命令不会把空字符串位置参数 `""` 当作子命令名消费），则锁定该命令并消费首个位置参数；子命令声明的同名选项会覆盖全局选项（包括 `mri` 配置、校验与 `render_help`）。
   - 若未命中任何具名子命令，查找默认命令（`name == ""` 或别名含 `"!"`）；仍未命中则进入纯全局解析模式。
2. **Stage 2（选项构建、默认值与类型变换）**：
   - 将 `--` 后透传参数同时写入 `Context.raw_rest` 与 `options["--"]`。
   - 若未启用 `ignore_option_default_value`，将所有已声明 `default` 写入对应选项名及其全部别名。
   - 当选项声明 `OptionType::Array` / `Strings` / `Numbers` 时：
     - **仅当该选项在本次输入中实际出现**（或有默认值）时才规范化为数组；省略的数组选项**不得**落键。
   - 当 `--foo [val]` 与 `--no-foo` 共存时，`mri` 不将 `foo` 标记为 boolean，确保 `--foo bar` 正确消耗 `bar`。
3. **Stage 3（Help/Version 短路、校验与参数绑定）**：
   - 若启用 `cli.help()` 且 `options["help"] == true`：短路返回 `ParseOutcome::Help(text)`（`run=true` 时同步 `println(text)`），不执行命令校验与 action；若已匹配子命令则保留 `matched_command_name()`（同时保持 `last_context = None`，使 `run_matched_command()` 仍为安全空操作）。
   - 若启用 `cli.version(...)` 且 `options["version"] == true` 且未命中具名子命令：短路返回 `ParseOutcome::Version(text)`（`run=true` 时同步 `println(text)`）。
   - 若命中命令（具名子命令或默认命令），执行全部四项校验（无论 `run=true` 还是 `run=false`）：
     1. 未知选项检测（除非命令启用 `allow_unknown_options`）→ `UnknownOption`
     2. 必填选项值检测 → `MissingOptionValue`
     3. 必填位置参数数量检测（含 `<...variadic>` 至少 1 参）→ `MissingRequiredArgs`
     4. 多余位置参数检测（无 variadic 时超出声明长度）→ `UnusedArgs`
   - 按 DSL 顺序绑定 `named_args` 与 `variadic_args` 构造 `Context`。标量读取方法（`Context::bool` / `string` / `int` / `double`）在选项重复形成非空 `Json::Array` 时采用 last-value-wins 取末元素，`Context::get` 与 `Context::strings` 保留完整数组。`CacError` 通过 `pub extend CacError with Show::{to_string}` 暴露 `err.to_string()` 点语法。
4. **Stage 4（结果返回与动作分发）**：
   - 若 `run=true` 且命中命令绑定了 `action`，调用 `action(ctx)`；action 抛出的 `CacError` 原样透传，其他错误包装为 `CacError::ActionError(err.to_string())`。
   - 返回 `ParseOutcome::Matched(ctx)`。

---

## 4. 错误契约矩阵

| 错误类型与变体 | 触发条件 |
| :--- | :--- |
| `MriError::DotPathConflict(path)` | 点号路径写入时中间节点已被非对象/非数组标量占用（如 `--a=1 --a.b=2`） |
| `CacError::InvalidDsl(msg)` | 命令或选项 DSL 语法非法（空括号、顺序错位、重复参数名、非法选项名） |
| `CacError::UnknownOption(flag)` | 命中命令且未启用 `allow_unknown_options` 时出现未声明选项 |
| `CacError::MissingOptionValue(raw_name)` | 声明了 `<val>` 的必填选项仅作为布尔出现（且非合法 `--no-xxx` 取反） |
| `CacError::MissingRequiredArgs(command~, expected~, actual~)` | 位置参数数量少于必填参数数量 |
| `CacError::UnusedArgs(command~, args~)` | 无 variadic 声明时位置参数数量超出声明数量 |
| `CacError::DotPathConflict(path)` | 由 `MriError::DotPathConflict` 映射而来 |
| `CacError::ActionError(msg)` | 命令 `.action(...)` 执行期间抛出的非 `CacError` 异常 |

---

## 5. SDD 变更与维护流程

任何新增或修改公开 API 的改动必须严格按以下顺序执行：

1. 更新本规范文档 `docs/SDD.md` 与对应包的 `*_spec.mbt`（`declare` 声明）。
2. 在 `*_valid_test.mbt` / `*_invalid_test.mbt` / `*_help_test.mbt` 中补充黑盒测试。
3. 运行 `moon check` 确认契约与黑盒测试在实现前即通过类型检查。
4. 在对应实现文件（`*.mbt`）中完成实现。
5. 运行全套验证：`moon check --target all --warn-list +73 && moon test -v && moon info && moon fmt`，并审阅 `pkg.generated.mbti` 差异。
