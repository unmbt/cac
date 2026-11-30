import {
  DEFAULT_MRI_CONFIG,
  formatCacResultAnsi,
  formatMriResultAnsi,
  runCacDemo,
  runMri,
  splitShellArgs,
  type MriParseConfig,
} from './cacBridge';
import { CAC_VERSION } from './version';

export type TerminalScenarioId = 'mri' | 'cli' | 'decode' | 'help';

export interface TerminalStep {
  /** Text chunk written to xterm.js (supports ANSI escape codes) */
  text: string;
  /** Delay in milliseconds before writing this chunk */
  delayMs: number;
  /** Whether to stream character-by-character like human typing */
  typewriter?: boolean;
  /** Milliseconds per character when typewriter is true */
  charDelayMs?: number;
}

export interface TerminalScenario {
  id: TerminalScenarioId;
  label: string;
  command: string;
  caption: string;
  prompt: string;
  steps: TerminalStep[];
}

export interface MriInteractiveState {
  booleans: string[];
  strings: string[];
  coerce_numbers: boolean;
  camel_case: boolean;
  expand_dot_paths: boolean;
}

export function createDefaultMriState(): MriInteractiveState {
  return {
    booleans: [...DEFAULT_MRI_CONFIG.booleans],
    strings: [...DEFAULT_MRI_CONFIG.strings],
    coerce_numbers: DEFAULT_MRI_CONFIG.coerce_numbers,
    camel_case: DEFAULT_MRI_CONFIG.camel_case,
    expand_dot_paths: DEFAULT_MRI_CONFIG.expand_dot_paths,
  };
}

// ANSI color helpers (semantic 16-color palette mapped cleanly to both Light & Dark xterm themes)
const R = '\x1b[0m';
const BOLD = '\x1b[1m';
const DIM = '\x1b[2m';
const CYAN = '\x1b[36m';
const GREEN = '\x1b[32m';
const YELLOW = '\x1b[33m';
const MAGENTA = '\x1b[35m';

export const MRI_PROMPT = `${DIM}~/cac${R} ${MAGENTA}(mri)${R} ${CYAN}$${R} `;
export const CLI_PROMPT = `${DIM}~/cac${R} ${CYAN}(cli)${R} ${CYAN}$${R} `;

export function getPromptForScenario(id: TerminalScenarioId): string {
  return id === 'mri' ? MRI_PROMPT : CLI_PROMPT;
}

function linesToSteps(lines: string[], baseDelayMs = 55): TerminalStep[] {
  return lines.map((line, idx) => ({
    text: `${line}\r\n`,
    delayMs: idx === 0 ? 130 : baseDelayMs,
  }));
}

function buildMriScenario(): TerminalScenario {
  const command = 'mri build -rf --env.PORT=3000 -- moon test';
  const argv = ['build', '-rf', '--env.PORT=3000', '--', 'moon', 'test'];
  const config: MriParseConfig = { booleans: ['r', 'f'], expand_dot_paths: true };
  const outputLines = formatMriResultAnsi(argv, runMri(argv, config));

  return {
    id: 'mri',
    label: 'mri',
    command,
    caption: '真实 MoonBit → JS 引擎：直接键入任意命令行参数，实时观察 mri 分词、点路径与 -- 透传',
    prompt: MRI_PROMPT,
    steps: [
      { text: MRI_PROMPT, delayMs: 90 },
      { text: command, delayMs: 120, typewriter: true, charDelayMs: 26 },
      { text: '\r\n\r\n', delayMs: 180 },
      ...linesToSteps(outputLines, 50),
      {
        text: `\r\n${DIM}# 试试直接输入任意参数，例如: deploy -abc --env.NODE_ENV=prod --no-cache -- ls -la${R}\r\n`,
        delayMs: 110,
      },
    ],
  };
}

function buildCliScenario(): TerminalScenario {
  const command = 'cac-demo rm ./dist tmp -r --config app.toml';
  const argv = splitShellArgs(command).slice(1);
  const outputLines = formatCacResultAnsi(runCacDemo(argv));

  return {
    id: 'cli',
    label: 'cli',
    command,
    caption: '声明式子命令路由：别名 remove、必填+可变位置参数 <dir> [...otherDirs] 与全局选项合并',
    prompt: CLI_PROMPT,
    steps: [
      { text: CLI_PROMPT, delayMs: 90 },
      { text: command, delayMs: 120, typewriter: true, charDelayMs: 26 },
      { text: '\r\n\r\n', delayMs: 180 },
      ...linesToSteps(outputLines, 50),
      {
        text: `\r\n${DIM}# 试试: cac-demo remove ./out --force  或触发校验: cac-demo rm${R}\r\n`,
        delayMs: 110,
      },
    ],
  };
}

function buildDecodeScenario(): TerminalScenario {
  const command = 'cac-demo serve --port 8080 --debug';
  const argv = splitShellArgs(command).slice(1);
  const outputLines = formatCacResultAnsi(runCacDemo(argv));

  const buildCmd = 'cac-demo build src/main.mbt --no-minify --retry 3 --tag v1 --tag v2';
  const buildArgv = splitShellArgs(buildCmd).slice(1);
  const buildLines = formatCacResultAnsi(runCacDemo(buildArgv));

  return {
    id: 'decode',
    label: 'decode',
    command,
    caption: '原生 Json 选项模型：#derive(FromJson) 解码、--no-* 取反、可选值选项与数组归一化',
    prompt: CLI_PROMPT,
    steps: [
      { text: CLI_PROMPT, delayMs: 90 },
      { text: command, delayMs: 120, typewriter: true, charDelayMs: 28 },
      { text: '\r\n', delayMs: 160 },
      ...linesToSteps(outputLines, 42),
      { text: '\r\n' + CLI_PROMPT, delayMs: 200 },
      { text: buildCmd, delayMs: 120, typewriter: true, charDelayMs: 20 },
      { text: '\r\n', delayMs: 160 },
      ...linesToSteps(buildLines.slice(0, 7), 40),
    ],
  };
}

function buildHelpScenario(): TerminalScenario {
  const command = 'cac-demo --help';
  const outputLines = formatCacResultAnsi(runCacDemo(['--help']));

  return {
    id: 'help',
    label: 'help',
    command,
    caption: '纯字符串 Help / Version 渲染与结构化 CacError：永不隐式调用 exit()，天然适配单测',
    prompt: CLI_PROMPT,
    steps: [
      { text: CLI_PROMPT, delayMs: 90 },
      { text: command, delayMs: 120, typewriter: true, charDelayMs: 32 },
      { text: '\r\n\r\n', delayMs: 180 },
      ...linesToSteps(outputLines, 32),
    ],
  };
}

export const TERMINAL_SCENARIOS: TerminalScenario[] = [
  buildMriScenario(),
  buildCliScenario(),
  buildDecodeScenario(),
  buildHelpScenario(),
];

export function getScenarioById(id: TerminalScenarioId): TerminalScenario {
  return TERMINAL_SCENARIOS.find((s) => s.id === id) ?? TERMINAL_SCENARIOS[0];
}

function parseBoolToggle(val: string | undefined): boolean | null {
  if (!val) return null;
  const norm = val.toLowerCase();
  if (norm === 'on' || norm === 'true' || norm === '1') return true;
  if (norm === 'off' || norm === 'false' || norm === '0') return false;
  return null;
}

/**
 * Evaluates user-typed commands inside the interactive xterm.js prompt using the
 * real MoonBit-compiled `unmbt/cac/mri` and `unmbt/cac` ES Module.
 */
export function evaluateInteractiveCommand(
  rawInput: string,
  activeScenario: TerminalScenarioId = 'mri',
  mriState: MriInteractiveState = createDefaultMriState(),
): {
  lines: string[];
  clear?: boolean;
  switchScenario?: TerminalScenarioId;
} {
  const input = rawInput.trim();
  if (!input) return { lines: [] };

  if (input === 'clear' || input === 'cls') {
    return { lines: [], clear: true };
  }

  if (input === 'help' || input === '?') {
    return {
      lines: [
        `${BOLD}unmbt/cac${R} v${CAC_VERSION} ${DIM}— 实时 MoonBit → JS 在线交互终端${R}`,
        '',
        `  ${MAGENTA}mri <任意参数>${R}         调用真实 @mri.parse() 解析任意参数`,
        `  ${CYAN}cac-demo --help${R}       查看演示 CLI 全部子命令与选项`,
        `  ${CYAN}cac-demo rm ./a -r${R}    子命令 + 必填/可变位置参数演示`,
        `  ${CYAN}cac-demo serve --port 8080 --debug${R}  #derive(FromJson) 解码演示`,
        `  ${CYAN}cac-demo build --no-minify --retry 3 --env.PORT=3000${R}`,
        `  ${CYAN}cac-demo -v${R}           查看版本 · 试试 ${YELLOW}cac-demo rm${R} 触发校验错误`,
        `  ${DIM}:config · :coerce on|off · :dots on|off · :camel on|off · :bool r,f · clear${R}`,
      ],
    };
  }

  // Live mri ParseConfig controls
  if (input === ':config') {
    return {
      lines: [
        `${BOLD}mri ParseConfig${R} ${DIM}(当前交互配置)${R}`,
        `  coerce_numbers   = ${MAGENTA}${String(mriState.coerce_numbers)}${R}`,
        `  camel_case       = ${MAGENTA}${String(mriState.camel_case)}${R}`,
        `  expand_dot_paths = ${MAGENTA}${String(mriState.expand_dot_paths)}${R}`,
        `  booleans         = ${JSON.stringify(mriState.booleans)}`,
        `  strings          = ${JSON.stringify(mriState.strings)}`,
      ],
    };
  }

  if (input === ':reset') {
    const fresh = createDefaultMriState();
    mriState.booleans = fresh.booleans;
    mriState.strings = fresh.strings;
    mriState.coerce_numbers = fresh.coerce_numbers;
    mriState.camel_case = fresh.camel_case;
    mriState.expand_dot_paths = fresh.expand_dot_paths;
    return { lines: [`${GREEN}✓${R} 已重置 mri ParseConfig 为默认值`] };
  }

  if (input.startsWith(':coerce')) {
    const next = parseBoolToggle(input.split(/\s+/)[1]);
    if (next === null) {
      return { lines: [`${YELLOW}用法:${R} :coerce on | off`] };
    }
    mriState.coerce_numbers = next;
    return { lines: [`${GREEN}✓${R} mri.coerce_numbers = ${MAGENTA}${String(next)}${R}`] };
  }

  if (input.startsWith(':dots')) {
    const next = parseBoolToggle(input.split(/\s+/)[1]);
    if (next === null) {
      return { lines: [`${YELLOW}用法:${R} :dots on | off`] };
    }
    mriState.expand_dot_paths = next;
    return { lines: [`${GREEN}✓${R} mri.expand_dot_paths = ${MAGENTA}${String(next)}${R}`] };
  }

  if (input.startsWith(':camel')) {
    const next = parseBoolToggle(input.split(/\s+/)[1]);
    if (next === null) {
      return { lines: [`${YELLOW}用法:${R} :camel on | off`] };
    }
    mriState.camel_case = next;
    return { lines: [`${GREEN}✓${R} mri.camel_case = ${MAGENTA}${String(next)}${R}`] };
  }

  if (input.startsWith(':bool')) {
    const rawKeys = input.slice(':bool'.length).trim();
    mriState.booleans = rawKeys
      ? rawKeys.split(/[,\s]+/).map((s) => s.trim()).filter(Boolean)
      : [];
    return {
      lines: [`${GREEN}✓${R} mri.booleans = ${JSON.stringify(mriState.booleans)}`],
    };
  }

  const tokens = splitShellArgs(input);
  if (tokens.length === 0) return { lines: [] };

  const head = tokens[0];

  // Explicit `mri ...` invocation from any tab
  if (head === 'mri') {
    const argv = tokens.slice(1);
    return { lines: formatMriResultAnsi(argv, runMri(argv, mriState)) };
  }

  // Explicit `cac-demo ...` or `cac ...` invocation from any tab
  if (head === 'cac-demo' || head === 'cac') {
    const argv = tokens.slice(1);
    return { lines: formatCacResultAnsi(runCacDemo(argv)) };
  }

  // Zero-friction mode: interpret raw tokens directly according to the active tab
  if (activeScenario === 'mri') {
    return { lines: formatMriResultAnsi(tokens, runMri(tokens, mriState)) };
  }

  return { lines: formatCacResultAnsi(runCacDemo(tokens)) };
}
