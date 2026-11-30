import { run_cac_demo_json, run_mri_json } from '../generated/cac_web_demo.mjs';

export interface MriParseConfig {
  alias_map?: Record<string, string[]>;
  booleans?: string[];
  strings?: string[];
  coerce_numbers?: boolean;
  camel_case?: boolean;
  expand_dot_paths?: boolean;
}

export interface MriSuccessResult {
  ok: true;
  args: string[];
  raw_rest: string[];
  options: Record<string, unknown>;
}

export interface BridgeErrorDetail {
  kind: string;
  message: string;
  detail?: unknown;
}

export interface MriErrorResult {
  ok: false;
  error: BridgeErrorDetail;
}

export type MriResult = MriSuccessResult | MriErrorResult;

export type CacResult =
  | { ok: true; kind: 'help'; text: string }
  | { ok: true; kind: 'version'; text: string }
  | {
      ok: true;
      kind: 'matched';
      command: string;
      args: string[];
      named_args: Record<string, string>;
      variadic_name: string | null;
      variadic_args: string[];
      raw_rest: string[];
      options: Record<string, unknown>;
      decoded?: Record<string, unknown>;
      decode_error?: string;
    }
  | { ok: false; error: BridgeErrorDetail };

export const DEFAULT_MRI_CONFIG: Required<
  Pick<MriParseConfig, 'coerce_numbers' | 'camel_case' | 'expand_dot_paths' | 'booleans' | 'strings'>
> = {
  booleans: [],
  strings: [],
  coerce_numbers: false,
  camel_case: true,
  expand_dot_paths: true,
};

/**
 * Tokenizes a shell-like command line string into an `argv` array, supporting
 * single quotes, double quotes, and backslash escapes.
 */
export function splitShellArgs(input: string): string[] {
  const tokens: string[] = [];
  let current = '';
  let hasToken = false;
  let quote: "'" | '"' | null = null;

  for (let i = 0; i < input.length; i += 1) {
    const ch = input[i];

    if (quote === "'") {
      if (ch === "'") {
        quote = null;
      } else {
        current += ch;
      }
      continue;
    }

    if (quote === '"') {
      if (ch === '"') {
        quote = null;
      } else if (ch === '\\' && i + 1 < input.length) {
        const next = input[i + 1];
        if (next === '"' || next === '\\') {
          current += next;
          i += 1;
        } else {
          current += ch;
        }
      } else {
        current += ch;
      }
      continue;
    }

    if (ch === "'" || ch === '"') {
      quote = ch;
      hasToken = true;
      continue;
    }

    if (ch === '\\' && i + 1 < input.length) {
      current += input[i + 1];
      hasToken = true;
      i += 1;
      continue;
    }

    if (/\s/.test(ch)) {
      if (hasToken) {
        tokens.push(current);
        current = '';
        hasToken = false;
      }
      continue;
    }

    current += ch;
    hasToken = true;
  }

  if (hasToken) {
    tokens.push(current);
  }

  return tokens;
}

/**
 * Invokes the real MoonBit-compiled `unmbt/cac/mri` parser.
 */
export function runMri(argv: string[], config?: MriParseConfig): MriResult {
  const raw = run_mri_json(
    JSON.stringify(argv),
    JSON.stringify({ ...DEFAULT_MRI_CONFIG, ...config }),
  );
  return JSON.parse(raw) as MriResult;
}

/**
 * Invokes the real MoonBit-compiled `unmbt/cac` demo CLI (`run=false`).
 */
export function runCacDemo(argv: string[]): CacResult {
  const raw = run_cac_demo_json(JSON.stringify(argv));
  return JSON.parse(raw) as CacResult;
}

// Semantic 16-color ANSI codes mapped cleanly to both Light & Dark xterm themes
const R = '\x1b[0m';
const BOLD = '\x1b[1m';
const DIM = '\x1b[2m';
const CYAN = '\x1b[36m';
const GREEN = '\x1b[32m';
const YELLOW = '\x1b[33m';
const MAGENTA = '\x1b[35m';
const BLUE = '\x1b[34m';
const RED = '\x1b[31m';

export function formatJsonAnsiInline(value: unknown): string {
  if (value === null) return `${DIM}null${R}`;
  if (typeof value === 'boolean') return `${MAGENTA}${String(value)}${R}`;
  if (typeof value === 'number') return `${YELLOW}${String(value)}${R}`;
  if (typeof value === 'string') return `${GREEN}${JSON.stringify(value)}${R}`;
  if (Array.isArray(value)) {
    if (value.length === 0) return `${DIM}[]${R}`;
    return `[${value.map(formatJsonAnsiInline).join(', ')}]`;
  }
  if (typeof value === 'object') {
    const entries = Object.entries(value as Record<string, unknown>);
    if (entries.length === 0) return `${DIM}{}${R}`;
    const inner = entries
      .map(([k, v]) => `${CYAN}${JSON.stringify(k)}${R}: ${formatJsonAnsiInline(v)}`)
      .join(', ');
    return `{ ${inner} }`;
  }
  return String(value);
}

export function formatJsonAnsiBlock(value: unknown, baseIndent = '  '): string[] {
  const pretty = JSON.stringify(value, null, 2);
  if (!pretty) return [`${baseIndent}${DIM}null${R}`];
  return pretty.split('\n').map((line) => {
    const colored = line
      .replace(/^(\s*)"([^"]+)"(:)/, `$1${CYAN}"$2"${R}$3`)
      .replace(/:\s*"((?:[^"\\]|\\.)*)"(,?)$/, `: ${GREEN}"$1"${R}$2`)
      .replace(/:\s*(true|false)(,?)$/, `: ${MAGENTA}$1${R}$2`)
      .replace(/:\s*(-?\d+(?:\.\d+)?)(,?)$/, `: ${YELLOW}$1${R}$2`)
      .replace(/:\s*(null)(,?)$/, `: ${DIM}$1${R}$2`);
    return `${baseIndent}${colored}`;
  });
}

export function formatMriResultAnsi(argv: string[], result: MriResult): string[] {
  if (!result.ok) {
    return [
      `${RED}${BOLD}✗ MriError::${result.error.kind}${R} ${result.error.message}`,
      `${DIM}  argv: ${JSON.stringify(argv)}${R}`,
    ];
  }

  const lines: string[] = [
    `${GREEN}✓${R} ${BOLD}@mri.parse${R} ${DIM}(${argv.length} token${argv.length === 1 ? '' : 's'} · MoonBit JS)${R}`,
    `  ${BLUE}args${R}      ${formatJsonAnsiInline(result.args)}`,
    `  ${BLUE}raw_rest${R}  ${formatJsonAnsiInline(result.raw_rest)}`,
    `  ${BLUE}options${R}`,
  ];

  const optKeys = Object.keys(result.options);
  if (optKeys.length === 0) {
    lines[lines.length - 1] += `   ${DIM}{}${R}`;
  } else {
    lines.push(...formatJsonAnsiBlock(result.options, '    '));
  }

  return lines;
}

export function formatCacResultAnsi(result: CacResult): string[] {
  if (!result.ok) {
    return [
      `${RED}${BOLD}✗ CacError::${result.error.kind}${R}`,
      `  ${result.error.message}`,
      `${DIM}  tip: run \`cac-demo --help\` or \`cac-demo <cmd> --help\`${R}`,
    ];
  }

  if (result.kind === 'help') {
    const rendered = result.text.split('\n').map((line) => {
      if (/^(Usage|Commands|Options|Examples):$/.test(line)) {
        return `${CYAN}${BOLD}${line}${R}`;
      }
      if (line.startsWith('cac-demo/')) {
        return `${BOLD}${line}${R}`;
      }
      return line;
    });
    return [
      `${BLUE}ℹ${R} ${DIM}ParseOutcome::Help (pure string · 0 exit)${R}`,
      ...rendered,
    ];
  }

  if (result.kind === 'version') {
    return [
      `${BLUE}ℹ${R} ${DIM}ParseOutcome::Version${R}`,
      `${BOLD}${result.text}${R}`,
    ];
  }

  const cmdLabel = result.command ? `${CYAN}${result.command}${R}` : `${DIM}(global / default)${R}`;
  const lines: string[] = [
    `${GREEN}✓${R} ${BOLD}ParseOutcome::Matched${R} ${DIM}· command:${R} ${cmdLabel}`,
  ];

  if (Object.keys(result.named_args).length > 0) {
    lines.push(`  ${BLUE}named_args${R}    ${formatJsonAnsiInline(result.named_args)}`);
  } else if (result.args.length > 0) {
    lines.push(`  ${BLUE}args${R}          ${formatJsonAnsiInline(result.args)}`);
  }

  if (result.variadic_name) {
    lines.push(
      `  ${BLUE}${result.variadic_name}${R}    ${formatJsonAnsiInline(result.variadic_args)}`,
    );
  }

  if (result.raw_rest.length > 0) {
    lines.push(`  ${BLUE}raw_rest${R}      ${formatJsonAnsiInline(result.raw_rest)}`);
  }

  lines.push(`  ${BLUE}options${R}`);
  lines.push(...formatJsonAnsiBlock(result.options, '    '));

  if (result.decoded) {
    lines.push(
      `  ${MAGENTA}ctx.decode()${R}  ${DIM}#derive(FromJson) ServeConfig ->${R} ${formatJsonAnsiInline(result.decoded)}`,
    );
  } else if (result.decode_error) {
    lines.push(`  ${YELLOW}decode_error${R}  ${result.decode_error}`);
  }

  return lines;
}
