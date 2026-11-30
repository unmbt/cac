export interface DocNavItem {
  slug: string;
  title: string;
  subtitle?: string;
  repoPath: string;
  sectionId: string;
}

export interface DocNavSection {
  id: string;
  title: string;
  defaultOpen?: boolean;
  items: DocNavItem[];
}

export const DOC_SECTIONS: DocNavSection[] = [
  {
    id: 'guide',
    title: '指南与规范',
    defaultOpen: true,
    items: [
      {
        slug: 'quickstart',
        title: '快速开始',
        subtitle: '安装、DSL 速查与核心理念',
        repoPath: 'README.mbt.md',
        sectionId: 'guide',
      },
      {
        slug: 'design',
        title: '架构与设计',
        subtitle: '两层解耦、与 argparse 对比及解析流水线',
        repoPath: 'docs/DESIGN.md',
        sectionId: 'guide',
      },
      {
        slug: 'sdd',
        title: 'SDD 规范与错误矩阵',
        subtitle: '词法规则、DSL 约束、管道不变量与 CacError',
        repoPath: 'docs/SDD.md',
        sectionId: 'guide',
      },
    ],
  },
  {
    id: 'skills',
    title: 'Agent Skills 与参考',
    defaultOpen: true,
    items: [
      {
        slug: 'skills/unmbt-cac',
        title: 'unmbt/cac Agent 指南',
        subtitle: 'AI 编码 Agent 使用 cac 与 mri 的核心规范',
        repoPath: 'skills/unmbt-cac/SKILL.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/basic-usage',
        title: '基础用法与全局选项',
        subtitle: '无子命令的轻量参数与全局选项解析',
        repoPath: 'skills/unmbt-cac/references/basic-usage.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/sub-commands',
        title: '子命令与可变参数',
        subtitle: '别名、必填/可选/可变位置参数与 action',
        repoPath: 'skills/unmbt-cac/references/sub-commands.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/default-command',
        title: '默认命令',
        subtitle: '使用 "" 或 alias_name("!") 定义默认命令',
        repoPath: 'skills/unmbt-cac/references/default-command.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/negated-option',
        title: '取反选项与配对',
        subtitle: '--no-* 自动取反及与带值选项安全共存',
        repoPath: 'skills/unmbt-cac/references/negated-option.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/dot-nested-options',
        title: '点路径嵌套与数组选项',
        subtitle: '--env.PORT=3000、数组索引与 OptionType::Array',
        repoPath: 'skills/unmbt-cac/references/dot-nested-options.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/json-match-and-decode',
        title: 'Json 匹配与 FromJson 解码',
        subtitle: '原生 Json 模式匹配与 ctx.decode() 强类型解码',
        repoPath: 'skills/unmbt-cac/references/json-match-and-decode.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/help-and-version',
        title: '帮助、版本与快照测试',
        subtitle: 'render_help、自定义 HelpSection 与快照验证',
        repoPath: 'skills/unmbt-cac/references/help-and-version.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/async-and-testing',
        title: 'async fn main 与单测',
        subtitle: 'parse(run=false) 纯解析与副作用隔离',
        repoPath: 'skills/unmbt-cac/references/async-and-testing.md',
        sectionId: 'skills',
      },
      {
        slug: 'skills/mri-standalone',
        title: '独立使用 unmbt/cac/mri',
        subtitle: '零依赖底层 argv 分词、短参合并与 -- 透传',
        repoPath: 'skills/unmbt-cac/references/mri-standalone.md',
        sectionId: 'skills',
      },
    ],
  },
];

export const ALL_DOCS: DocNavItem[] = DOC_SECTIONS.flatMap((section) => section.items);

export function getDocBySlug(slug: string): DocNavItem | undefined {
  return ALL_DOCS.find((doc) => doc.slug === slug);
}

export function getDocNeighbors(slug: string): {
  prev?: DocNavItem;
  next?: DocNavItem;
} {
  const index = ALL_DOCS.findIndex((doc) => doc.slug === slug);
  if (index === -1) return {};
  return {
    prev: index > 0 ? ALL_DOCS[index - 1] : undefined,
    next: index < ALL_DOCS.length - 1 ? ALL_DOCS[index + 1] : undefined,
  };
}

export interface SearchHit {
  item: DocNavItem;
  sectionTitle: string;
  snippet: string;
  score: number;
}

export function searchDocs(
  query: string,
  contentByRepoPath: Record<string, string>,
): SearchHit[] {
  const normalized = query.trim().toLowerCase();
  if (!normalized) return [];

  const sectionNameMap = new Map(DOC_SECTIONS.map((s) => [s.id, s.title]));
  const hits: SearchHit[] = [];

  for (const item of ALL_DOCS) {
    const rawContent = contentByRepoPath[item.repoPath] ?? '';
    const titleLower = item.title.toLowerCase();
    const subtitleLower = (item.subtitle ?? '').toLowerCase();
    const contentLower = rawContent.toLowerCase();

    let score = 0;
    if (titleLower.includes(normalized)) score += 100;
    if (subtitleLower.includes(normalized)) score += 40;
    const bodyIdx = contentLower.indexOf(normalized);
    if (bodyIdx !== -1) score += 20;

    if (score > 0) {
      let snippet = item.subtitle ?? '';
      if (bodyIdx !== -1) {
        const start = Math.max(0, bodyIdx - 36);
        const end = Math.min(rawContent.length, bodyIdx + normalized.length + 72);
        snippet = rawContent
          .slice(start, end)
          .replace(/[#`*>\[\]]/g, '')
          .replace(/\s+/g, ' ')
          .trim();
        if (start > 0) snippet = `…${snippet}`;
        if (end < rawContent.length) snippet = `${snippet}…`;
      }
      hits.push({
        item,
        sectionTitle: sectionNameMap.get(item.sectionId) ?? '文档',
        snippet,
        score,
      });
    }
  }

  return hits.sort((a, b) => b.score - a.score).slice(0, 12);
}

/**
 * Extracts the Chinese primary section from README.mbt.md so the Quickstart
 * page reads naturally without duplicating the English half.
 */
export function extractChineseReadme(raw: string): string {
  const startMarker = '## 🇨🇳 中文';
  const endMarker = '<a id="-english"></a>';
  const startIdx = raw.indexOf(startMarker);
  const endIdx = raw.indexOf(endMarker);
  if (startIdx === -1) return raw;
  const slice =
    endIdx > startIdx
      ? raw.slice(startIdx + startMarker.length, endIdx)
      : raw.slice(startIdx + startMarker.length);
  return `# unmbt/cac 快速开始\n\n> 声明即契约，链式而自洽 — 零第三方依赖的 MoonBit 声明式 CLI 框架与 \`mri\` 参数分词器。\n\n${slice
    .replace(/<div align="right">[\s\S]*?<\/div>/g, '')
    .replace(/\n---\s*$/, '')
    .trim()}`;
}
