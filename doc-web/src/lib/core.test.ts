import test from 'node:test';
import assert from 'node:assert/strict';
import {
  computeCircularRevealGeometry,
  nextThemePreference,
  parseStoredTheme,
  resolveTheme,
  resolveThemeTransitionOrigin,
} from './theme';
import {
  computeSectionProgress,
  computeTimelineState,
} from './scrollTimeline';
import {
  extractHeadings,
  rehypeHeadingIds,
  resolveRelativeDocSlug,
  slugifyHeading,
  stripFrontMatter,
} from './markdown';
import {
  ALL_DOCS,
  DOC_SECTIONS,
  extractChineseReadme,
  getDocBySlug,
  getDocNeighbors,
  searchDocs,
} from './docsCatalog';
import {
  createDefaultMriState,
  evaluateInteractiveCommand,
  getScenarioById,
} from './terminalScripts';
import {
  runCacDemo,
  runMri,
  splitShellArgs,
} from './cacBridge';
import {
  DEFAULT_SMOOTH_SCROLL_CONFIG,
  accumulateScrollTarget,
  normalizeWheelDelta,
  softLimitWheelDelta,
  stepInertialScroll,
} from './smoothScroll';
import {
  highlightCodeLines,
  normalizeCodeLanguage,
} from './highlight';
import {
  INITIAL_PAN_ZOOM_STATE,
  applyPanDelta,
  clampScale,
  computePinchSnapshot,
  computeWheelZoomScale,
  stepPinchTransform,
  zoomAtPoint,
} from './panZoom';

test('theme defaults to system and toggles with immediate visual change', () => {
  assert.equal(parseStoredTheme(null), 'system');
  assert.equal(resolveTheme('system', true), 'dark');
  assert.equal(resolveTheme('system', false), 'light');

  const step1Dark = nextThemePreference('system', true);
  assert.equal(step1Dark, 'light');
  assert.equal(resolveTheme(step1Dark, true), 'light');
  assert.equal(nextThemePreference(step1Dark, true), 'system');

  const step1Light = nextThemePreference('system', false);
  assert.equal(step1Light, 'dark');
  assert.equal(resolveTheme(step1Light, false), 'dark');
  assert.equal(nextThemePreference(step1Light, false), 'system');
});

test('circular View Transition origin and radius geometry cover full viewport from click or keyboard', () => {
  const viewport = { width: 1440, height: 900 };
  const buttonRect = { left: 1200, top: 14, width: 36, height: 36 };

  const pointerOrigin = resolveThemeTransitionOrigin(
    { clientX: 1215, clientY: 31, detail: 1 },
    buttonRect,
    viewport,
  );
  assert.deepEqual(pointerOrigin, { x: 1215, y: 31 });

  const keyboardOrigin = resolveThemeTransitionOrigin(
    { clientX: 0, clientY: 0, detail: 0 },
    buttonRect,
    viewport,
  );
  assert.deepEqual(keyboardOrigin, { x: 1218, y: 32 });

  const geom = computeCircularRevealGeometry(pointerOrigin, viewport);
  assert.equal(geom.x, 1215);
  assert.equal(geom.y, 31);
  assert.ok(Math.abs(geom.endRadius - Math.hypot(1215, 900 - 31)) < 0.001);

  const clamped = computeCircularRevealGeometry({ x: -40, y: 1200 }, viewport);
  assert.equal(clamped.x, 0);
  assert.equal(clamped.y, 900);
  assert.ok(Math.abs(clamped.endRadius - Math.hypot(1440, 900)) < 0.001);
});

test('scroll timeline computes bounded progress and active chapters', () => {
  assert.equal(computeSectionProgress(200, 2000, 800), 0);
  assert.equal(computeSectionProgress(-600, 2000, 800), 0.5);
  assert.equal(computeSectionProgress(-1600, 2000, 800), 1);

  const start = computeTimelineState(0, 5);
  assert.equal(start.activeIndex, 0);
  assert.equal(start.weights[0], 1);

  const mid = computeTimelineState(0.5, 5);
  assert.equal(mid.activeIndex, 2);
  assert.equal(mid.weights[2], 1);

  const end = computeTimelineState(1, 5);
  assert.equal(end.activeIndex, 4);
  assert.equal(end.weights[4], 1);
});

test('markdown heading extraction ignores fenced code blocks and deduplicates IDs', () => {
  const md = [
    '# Title',
    '## 快速开始',
    '```bash',
    '## not a heading',
    '```',
    '### CLI `mri` 解析',
    '## 快速开始',
  ].join('\n');

  const headings = extractHeadings(md);
  assert.equal(headings.length, 3);
  assert.equal(headings[0].id, slugifyHeading('快速开始'));
  assert.equal(headings[1].text, 'CLI mri 解析');
  assert.equal(headings[2].id, `${slugifyHeading('快速开始')}-1`);

  const ast: {
    type: string;
    children: Array<{
      type: string;
      tagName: string;
      properties: Record<string, unknown>;
      children: unknown[];
    }>;
  } = {
    type: 'root',
    children: [
      { type: 'element', tagName: 'h2', properties: {}, children: [{ type: 'text', value: '快速开始' }] },
      {
        type: 'element',
        tagName: 'h3',
        properties: {},
        children: [
          { type: 'text', value: 'CLI ' },
          { type: 'element', tagName: 'code', children: [{ type: 'text', value: 'mri' }] },
          { type: 'text', value: ' 解析' },
        ],
      },
      { type: 'element', tagName: 'h2', properties: {}, children: [{ type: 'text', value: '快速开始' }] },
    ],
  };
  rehypeHeadingIds()(ast as never);
  assert.deepEqual(
    ast.children.map((node) => node.properties.id),
    headings.map((h) => h.id),
  );
});

test('relative doc link resolution maps unmbt/cac markdown paths to SPA routes', () => {
  assert.deepEqual(
    resolveRelativeDocSlug('README.mbt.md', 'docs/DESIGN.md'),
    { route: '/docs/design', hash: undefined },
  );
  assert.deepEqual(
    resolveRelativeDocSlug('README.mbt.md', 'docs/SDD.md'),
    { route: '/docs/sdd', hash: undefined },
  );
  assert.deepEqual(
    resolveRelativeDocSlug('README.mbt.md', 'skills/unmbt-cac/SKILL.md'),
    { route: '/docs/skills/unmbt-cac', hash: undefined },
  );
  assert.deepEqual(
    resolveRelativeDocSlug('skills/unmbt-cac/SKILL.md', 'references/mri-standalone.md'),
    { route: '/docs/skills/mri-standalone', hash: undefined },
  );
  assert.deepEqual(
    resolveRelativeDocSlug('skills/unmbt-cac/references/mri-standalone.md', '../SKILL.md'),
    { route: '/docs/skills/unmbt-cac', hash: undefined },
  );
  assert.equal(
    resolveRelativeDocSlug('docs/DESIGN.md', 'https://github.com/unmbt/cac'),
    null,
  );

  assert.equal(
    stripFrontMatter('---\nname: unmbt-cac\ndescription: test\n---\n\n# unmbt/cac\n'),
    '# unmbt/cac\n',
  );
  assert.equal(stripFrontMatter('# No front matter\n'), '# No front matter\n');
});

test('docs catalog search, chinese readme extraction, and neighbor navigation work accurately', () => {
  assert.ok(ALL_DOCS.length >= 13);
  assert.equal(getDocBySlug('design')?.repoPath, 'docs/DESIGN.md');
  assert.equal(getDocBySlug('sdd')?.repoPath, 'docs/SDD.md');
  assert.equal(getDocBySlug('skills/unmbt-cac')?.repoPath, 'skills/unmbt-cac/SKILL.md');
  assert.equal(
    getDocBySlug('skills/mri-standalone')?.repoPath,
    'skills/unmbt-cac/references/mri-standalone.md',
  );

  const sectionIds = DOC_SECTIONS.map((s) => s.id);
  assert.deepEqual(sectionIds, ['guide', 'skills']);

  const neighbors = getDocNeighbors('design');
  assert.equal(neighbors.prev?.slug, 'quickstart');
  assert.equal(neighbors.next?.slug, 'sdd');

  const hits = searchDocs('mri', {
    'skills/unmbt-cac/references/mri-standalone.md': 'standalone unmbt/cac/mri tokenizer',
  });
  assert.ok(hits.length >= 1);
  assert.equal(hits[0].item.slug, 'skills/mri-standalone');

  const extracted = extractChineseReadme(
    'top\n## 🇨🇳 中文\n\n### 安装\n`moon add unmbt/cac`\n\n---\n<a id="-english"></a>\n## English',
  );
  assert.ok(extracted.includes('# unmbt/cac 快速开始'));
  assert.ok(extracted.includes('moon add unmbt/cac'));
  assert.ok(!extracted.includes('## English'));
});

test('MoonBit-compiled JS bridge parses arbitrary argv via real mri and cac engines', () => {
  assert.deepEqual(
    splitShellArgs(`build -rf --msg "hello world" 'a b' -- moon\\ test`),
    ['build', '-rf', '--msg', 'hello world', 'a b', '--', 'moon test'],
  );

  // Real @mri.parse: short-flag grouping, dot-path expansion, and -- passthrough
  const mriOk = runMri(
    ['build', '-rf', '--env.PORT=3000', '--', 'moon', 'test'],
    { booleans: ['r', 'f'], expand_dot_paths: true },
  );
  assert.equal(mriOk.ok, true);
  if (mriOk.ok) {
    assert.deepEqual(mriOk.args, ['build']);
    assert.deepEqual(mriOk.raw_rest, ['moon', 'test']);
    assert.deepEqual(mriOk.options, { r: true, f: true, env: { PORT: '3000' } });
  }

  // Real @mri.parse error: DotPathConflict
  const mriErr = runMri(['--a=1', '--a.b=2'], { expand_dot_paths: true });
  assert.equal(mriErr.ok, false);
  if (!mriErr.ok) {
    assert.equal(mriErr.error.kind, 'DotPathConflict');
  }

  // Real @cac.parse: subcommand + alias + variadic args + global option
  const rmRes = runCacDemo(['remove', './dist', 'tmp', '-r', '--config', 'app.toml']);
  assert.equal(rmRes.ok, true);
  if (rmRes.ok && rmRes.kind === 'matched') {
    assert.equal(rmRes.command, 'remove');
    assert.deepEqual(rmRes.named_args, { dir: './dist' });
    assert.deepEqual(rmRes.variadic_args, ['tmp']);
    assert.equal(rmRes.options.recursive, true);
    assert.equal(rmRes.options.config, 'app.toml');
  }

  // Real @cac.parse: FromJson decode on serve
  const serveRes = runCacDemo(['serve', '--port', '8080', '--debug']);
  assert.equal(serveRes.ok, true);
  if (serveRes.ok && serveRes.kind === 'matched') {
    assert.deepEqual(serveRes.decoded, { host: '127.0.0.1', port: 8080, debug: true });
  }

  // Real @cac.parse: Help, Version, and CacError
  const helpRes = runCacDemo(['--help']);
  assert.equal(helpRes.ok && helpRes.kind, 'help');
  const verRes = runCacDemo(['-v']);
  assert.equal(verRes.ok && verRes.kind, 'version');
  const errRes = runCacDemo(['rm']);
  assert.equal(errRes.ok, false);
  if (!errRes.ok) {
    assert.equal(errRes.error.kind, 'MissingRequiredArgs');
  }
});

test('interactive terminal evaluator handles free-form mri, cac-demo, config toggles, and clear', () => {
  assert.equal(getScenarioById('mri').id, 'mri');
  assert.equal(evaluateInteractiveCommand('clear').clear, true);
  assert.ok(evaluateInteractiveCommand('help').lines.some((l) => l.includes('mri')));

  const state = createDefaultMriState();
  const rawMri = evaluateInteractiveCommand('--env.PORT=3000 -ab', 'mri', state);
  assert.ok(rawMri.lines.some((l) => l.includes('PORT')));

  const toggle = evaluateInteractiveCommand(':coerce on', 'mri', state);
  assert.equal(state.coerce_numbers, true);
  assert.ok(toggle.lines.some((l) => l.includes('coerce_numbers')));

  const cliOut = evaluateInteractiveCommand('cac-demo serve --port 4000', 'cli', state);
  assert.ok(cliOut.lines.some((l) => l.includes('ServeConfig')));
});

test('smooth scroll soft-limits fast wheel bursts and caps maximum vertical velocity', () => {
  assert.equal(normalizeWheelDelta(3, 1, 900), 108);
  assert.ok(softLimitWheelDelta(1200, 190) <= 190);
  assert.ok(softLimitWheelDelta(-1200, 190) >= -190);
  assert.ok(Math.abs(softLimitWheelDelta(20, 190) - 20) < 0.5);

  const boundedTarget = accumulateScrollTarget(500, 1100, 180, 5000, 680);
  assert.equal(boundedTarget, 1180);

  const dtMs = 16;
  const maxAllowedStep = DEFAULT_SMOOTH_SCROLL_CONFIG.maxVelocityPxPerSec * (dtMs / 1000);
  const step = stepInertialScroll(0, 5000, dtMs, DEFAULT_SMOOTH_SCROLL_CONFIG);
  assert.equal(step.settled, false);
  assert.ok(step.nextY <= maxAllowedStep + 0.001);

  const done = stepInertialScroll(99.8, 100, 16, DEFAULT_SMOOTH_SCROLL_CONFIG);
  assert.equal(done.settled, true);
  assert.equal(done.nextY, 100);
});

test('shiki highlighter normalizes aliases and produces dual-theme syntax tokens losslessly', () => {
  assert.equal(normalizeCodeLanguage('sh'), 'bash');
  assert.equal(normalizeCodeLanguage('YML'), 'yaml');
  assert.equal(normalizeCodeLanguage('mbt'), 'moonbit');
  assert.equal(normalizeCodeLanguage('ps1'), 'powershell');
  assert.equal(normalizeCodeLanguage('jsonc'), 'json');
  assert.equal(normalizeCodeLanguage('text'), null);
  assert.equal(normalizeCodeLanguage('unknown-lang'), null);

  const samples: Array<{ lang: string; code: string }> = [
    { lang: 'bash', code: 'moon add unmbt/cac\nmoon test' },
    { lang: 'json', code: '{\n  "minify": true,\n  "target": "wasm"\n}' },
    { lang: 'yaml', code: 'name: Deploy Docs\non:\n  push:\n    branches: [master]' },
    { lang: 'moonbit', code: 'pub fn parse(argv : Array[String]) -> Int {\n  42\n}' },
    { lang: 'powershell', code: 'irm https://example.com/install.ps1 | iex' },
  ];

  for (const sample of samples) {
    const res = highlightCodeLines(sample.code, sample.lang);
    assert.equal(res.language, sample.lang);
    const roundTripped = res.lines.map((line) => line.map((t) => t.content).join('')).join('\n');
    assert.equal(roundTripped, sample.code);

    const flatTokens = res.lines.flat();
    const lightColors = new Set(flatTokens.map((t) => t.lightColor).filter(Boolean));
    const darkColors = new Set(flatTokens.map((t) => t.darkColor).filter(Boolean));
    assert.ok(lightColors.size >= 2, `expected multiple light token colors for ${sample.lang}`);
    assert.ok(darkColors.size >= 2, `expected multiple dark token colors for ${sample.lang}`);
  }

  const plain = highlightCodeLines('hello\nworld', 'text');
  assert.equal(plain.language, null);
  assert.equal(plain.lines.length, 2);
  assert.equal(plain.lines[0][0].content, 'hello');
});

test('pan-zoom gesture math anchors focal point on wheel zoom and supports two-finger pinch + pan', () => {
  assert.equal(clampScale(0.05), 0.4);
  assert.equal(clampScale(20), 6);

  assert.ok(computeWheelZoomScale(1, -120) > 1);
  assert.ok(computeWheelZoomScale(1, 120) < 1);

  const center = { x: 500, y: 400 };
  const focal = { x: 700, y: 500 };
  const zoomed = zoomAtPoint(INITIAL_PAN_ZOOM_STATE, 2, focal, center);
  assert.equal(zoomed.scale, 2);
  assert.equal(zoomed.x, -200);
  assert.equal(zoomed.y, -100);

  const panned = applyPanDelta(zoomed, 35, -20);
  assert.equal(panned.x, -165);
  assert.equal(panned.y, -120);

  const startPinch = computePinchSnapshot({ x: 450, y: 400 }, { x: 550, y: 400 });
  const endPinch = computePinchSnapshot({ x: 420, y: 430 }, { x: 620, y: 430 });
  assert.equal(startPinch.distance, 100);
  assert.deepEqual(startPinch.midpoint, { x: 500, y: 400 });
  assert.equal(endPinch.distance, 200);
  assert.deepEqual(endPinch.midpoint, { x: 520, y: 430 });

  const pinched = stepPinchTransform(INITIAL_PAN_ZOOM_STATE, startPinch, endPinch, center);
  assert.equal(pinched.scale, 2);
  assert.equal(pinched.x, 20);
  assert.equal(pinched.y, 30);
});
