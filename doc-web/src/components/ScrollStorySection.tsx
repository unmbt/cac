import { useEffect, useRef, useState } from 'react';
import {
  computeSectionProgress,
  computeTimelineState,
} from '../lib/scrollTimeline';
import { Phrases, Reveal, SpotlightCard } from './motion';

interface StoryChapter {
  index: string;
  title: string;
  command: string;
  summary: string;
  detail: string;
  docRoute: string;
}

const CHAPTERS: StoryChapter[] = [
  {
    index: '01.',
    title: '一行字符串 DSL，描述完整命令契约',
    command: 'cli.command("rm <dir> [...otherDirs]")',
    summary: '无需层层嵌套的样板结构体，直接用 <必填>、[可选]、[...可变] 与 -r, --recursive 链式声明命令与选项。',
    detail:
      '支持子命令别名、默认命令（"" 或 "!"）、可选值选项（--retry [n]）与自动 --no-* 取反；非法 DSL 统一在 parse() 入口以 CacError::InvalidDsl 报告。',
    docRoute: '/docs/skills/sub-commands',
  },
  {
    index: '02.',
    title: '独立零依赖的 mri 参数分词引擎',
    command: '@mri.parse(argv, config~)',
    summary: '底层 unmbt/cac/mri 可作为独立包单独引入，开箱处理短参合并、取反、点路径与 -- 透传。',
    detail:
      '支持 -rf 合并拆分、--env.PORT=3000 点路径嵌套对象、--list.0 数组索引自动构造、双向别名同步与安全的数字转型策略（默认保留前导零）。',
    docRoute: '/docs/skills/mri-standalone',
  },
  {
    index: '03.',
    title: '两阶段预匹配与严格结构校验',
    command: 'Stage 1 Pre-match → Stage 3 Validate',
    summary: '按各命令的选项元信息先锁定子命令，再合并全局选项精确解析，彻底消除同名选项在不同子命令间的歧义。',
    detail:
      '例如 build -p 作为布尔开关与 serve -p <port> 作为带值选项可和谐共存；命中命令后统一执行未知选项、缺值、必填与多余位置参数四项校验。',
    docRoute: '/docs/sdd',
  },
  {
    index: '04.',
    title: '原生 Json 模型与 FromJson 强类型解码',
    command: 'let cfg : ServeConfig = ctx.decode()',
    summary: '解析后的所有选项直接落为 MoonBit 原生 Json，既能直接模式匹配，也能一键解码为强类型结构体。',
    detail:
      '配合 #derive(FromJson) 或 ctx.string / int / double / bool / strings 类型化 getter，兼顾灵活脚本的轻巧与大型工具的类型安全。',
    docRoute: '/docs/skills/json-match-and-decode',
  },
  {
    index: '05.',
    title: '纯解析、零暗箱，天生适配 async 与单测',
    command: 'cli.parse(argv~, run=false)',
    summary: '库代码永不隐式调用 exit()，也不会在 parse(run=false) 时悄悄写 stdout，控制权 100% 留在调用方。',
    detail:
      '返回清晰的 ParseOutcome::Help(String) | Version(String) | Matched(Context)，无论在 async fn main 分发异步任务还是快照测试 Help 输出都游刃有余。',
    docRoute: '/docs/skills/async-and-testing',
  },
];

interface ScrollStorySectionProps {
  onNavigate: (route: string) => void;
}

function StageArtifact({ activeIndex }: { activeIndex: number }) {
  const counter = String(activeIndex + 1).padStart(2, '0');
  return (
    <SpotlightCard
      reveal={false}
      className="w-full min-w-0 overflow-hidden rounded-2xl border border-slate-900/[0.08] bg-white/85 p-6 shadow-[0_24px_60px_-36px_rgba(15,23,42,0.25)] backdrop-blur-sm sm:p-8 dark:border-white/[0.09] dark:bg-[#10121C]/90 dark:shadow-[0_28px_70px_-36px_rgba(0,0,0,0.8)]"
    >
      {/* Subtle top metadata line */}
      <div className="mb-6 flex items-center justify-between border-b border-slate-900/[0.07] pb-4 text-xs text-slate-500 dark:border-white/[0.07] dark:text-slate-400">
        <span key={`cmd-${activeIndex}`} className="moonset-fade-in min-w-0 truncate pr-3 font-mono">
          {CHAPTERS[activeIndex].command}
        </span>
        <span className="shrink-0 font-mono tabular-nums">
          <span className="inline-block overflow-hidden align-bottom">
            <span key={`n-${activeIndex}`} className="moonset-digit-in text-indigo-600 dark:text-indigo-400">
              {counter}
            </span>
          </span>{' '}
          / {String(CHAPTERS.length).padStart(2, '0')}
        </span>
      </div>

      <div key={`stage-${activeIndex}`} className="moonset-stage-in min-h-[356px]">
        <StageBody activeIndex={activeIndex} />
      </div>

      {/* Chapter progress pips */}
      <div aria-hidden="true" className="mt-6 flex gap-1.5">
        {CHAPTERS.map((chapter, idx) => (
          <span
            key={chapter.index}
            className={`h-1 flex-1 rounded-full transition-colors duration-500 ${
              idx <= activeIndex
                ? 'bg-indigo-500/80 dark:bg-indigo-400/80'
                : 'bg-slate-900/[0.07] dark:bg-white/[0.07]'
            }`}
          />
        ))}
      </div>
    </SpotlightCard>
  );
}

function StageBody({ activeIndex }: { activeIndex: number }) {
  return (
    <>
      {/* Stage 0: Declarative DSL */}
      {activeIndex === 0 && (
        <div className="space-y-4">
          <div className="font-mono text-xs text-slate-500 dark:text-slate-400">
            examples/subcommands/main.mbt
          </div>
          <pre className="overflow-x-auto rounded-xl border border-slate-900/[0.07] bg-slate-50/90 p-5 font-mono text-[13px] leading-relaxed text-slate-800 dark:border-white/[0.07] dark:bg-[#0A0C13] dark:text-slate-200">
{`let cli = @cac.new(name="my-cli")
cli.option("--config <path>", "Config path") |> ignore

cli
  .command("rm <dir> [...otherDirs]", description="Remove")
  .alias_name("remove")
  .option("-r, --recursive", "Remove recursively")
  .option("--force", "Force", default=Json::boolean(false))
  .action(ctx => {
    let dir = ctx.require_arg("dir")
    let others = ctx.rest()
    println("\\{dir} | \\{others.join(",")}")
  })
  |> ignore`}
          </pre>
          <div className="flex items-center justify-between text-xs text-slate-500 dark:text-slate-400">
            <span>流畅链式构建 · 延迟在 parse() 统一报 InvalidDsl</span>
            <span className="font-mono">unmbt/cac</span>
          </div>
        </div>
      )}

      {/* Stage 1: Standalone mri */}
      {activeIndex === 1 && (
        <div className="space-y-4">
          <div className="font-mono text-xs text-slate-500 dark:text-slate-400">
            @mri.parse(["build", "-rf", "--env.PORT=3000", "--", "moon", "test"])
          </div>
          <pre className="overflow-x-auto rounded-xl border border-slate-900/[0.07] bg-slate-50/90 p-5 font-mono text-[13px] leading-relaxed text-slate-800 dark:border-white/[0.07] dark:bg-[#0A0C13] dark:text-slate-200">
{`{
  "args":     ["build"],
  "raw_rest": ["moon", "test"],
  "options": {
    "r": true,
    "f": true,
    "env": { "PORT": "3000" }
  }
}`}
          </pre>
          <div className="grid grid-cols-2 gap-3 pt-1 font-mono text-xs">
            <div className="rounded-lg border border-slate-900/[0.07] bg-slate-50/70 px-3.5 py-2.5 dark:border-white/[0.07] dark:bg-white/[0.02]">
              <div className="text-slate-400">独立引入</div>
              <div className="mt-1 text-slate-800 dark:text-slate-200">unmbt/cac/mri</div>
            </div>
            <div className="rounded-lg border border-slate-900/[0.07] bg-slate-50/70 px-3.5 py-2.5 dark:border-white/[0.07] dark:bg-white/[0.02]">
              <div className="text-slate-400">路径冲突保护</div>
              <div className="mt-1 text-slate-800 dark:text-slate-200">MriError::DotPathConflict</div>
            </div>
          </div>
        </div>
      )}

      {/* Stage 2: 2-stage matching & error matrix */}
      {activeIndex === 2 && (
        <div className="space-y-5">
          <div className="flex items-center justify-between text-xs text-slate-500 dark:text-slate-400">
            <span>Validation &amp; Error Matrix · SDD §4</span>
            <span className="font-mono text-indigo-600 dark:text-indigo-400">
              strict · deterministic
            </span>
          </div>
          <div className="overflow-hidden rounded-xl border border-slate-900/[0.07] dark:border-white/[0.07]">
            <table className="w-full text-left font-mono text-xs tabular-nums">
              <thead className="bg-slate-50 text-slate-500 dark:bg-white/[0.03] dark:text-slate-400">
                <tr>
                  <th className="px-3.5 py-2.5 font-medium">CacError</th>
                  <th className="px-3.5 py-2.5 font-medium">触发场景</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-900/[0.06] text-slate-800 dark:divide-white/[0.06] dark:text-slate-200">
                <tr>
                  <td className="px-3.5 py-2.5 text-rose-600 dark:text-rose-400">UnknownOption</td>
                  <td className="px-3.5 py-2.5 font-sans text-slate-500 dark:text-slate-400">命中命令且出现未声明选项</td>
                </tr>
                <tr>
                  <td className="px-3.5 py-2.5 text-amber-600 dark:text-amber-400">MissingOptionValue</td>
                  <td className="px-3.5 py-2.5 font-sans text-slate-500 dark:text-slate-400">声明 &lt;val&gt; 的选项缺失值</td>
                </tr>
                <tr>
                  <td className="px-3.5 py-2.5 text-indigo-600 dark:text-indigo-400">MissingRequiredArgs</td>
                  <td className="px-3.5 py-2.5 font-sans text-slate-500 dark:text-slate-400">必填位置参数或 &lt;...rest&gt; 不足</td>
                </tr>
                <tr>
                  <td className="px-3.5 py-2.5 text-sky-600 dark:text-sky-400">UnusedArgs</td>
                  <td className="px-3.5 py-2.5 font-sans text-slate-500 dark:text-slate-400">无 variadic 时传入多余位置参数</td>
                </tr>
              </tbody>
            </table>
          </div>
          <div className="text-xs text-slate-500 dark:text-slate-400">
            子命令同名选项自动覆盖全局选项，也支持 <code className="font-mono">--tag &lt;v&gt;</code> 与{' '}
            <code className="font-mono">--no-tag (negate=false)</code> 安全共存。
          </div>
        </div>
      )}

      {/* Stage 3: Native Json & FromJson */}
      {activeIndex === 3 && (
        <div className="space-y-4">
          <div className="font-mono text-xs text-slate-500 dark:text-slate-400">
            examples/json_match/main.mbt · #derive(FromJson)
          </div>
          <pre className="overflow-x-auto rounded-xl border border-slate-900/[0.07] bg-slate-50/90 p-5 font-mono text-[13px] leading-relaxed text-slate-800 dark:border-white/[0.07] dark:bg-[#0A0C13] dark:text-slate-200">
{`#derive(Debug, FromJson)
struct ServeConfig {
  host : String
  port : Int32
  debug : Bool
}

match ctx.options {
  { "host": String(h), "port": Number(p, ..), .. } =>
    println("\\{h}:\\{p}")
  _ => ()
}
let cfg : ServeConfig = ctx.decode()`}
          </pre>
          <div className="flex items-center justify-between text-xs text-slate-500 dark:text-slate-400">
            <span>原生 Json 模式匹配 + 强类型结构体解码</span>
            <span className="font-mono">ctx.decode()</span>
          </div>
        </div>
      )}

      {/* Stage 4: Pure parsing & async fn main */}
      {activeIndex === 4 && (
        <div className="space-y-4">
          <div className="font-mono text-xs text-slate-500 dark:text-slate-400">
            async fn main · 0 exit() · 0 implicit stdout
          </div>
          <pre className="overflow-x-auto rounded-xl border border-slate-900/[0.07] bg-slate-50/90 p-5 font-mono text-[13px] leading-relaxed text-slate-800 dark:border-white/[0.07] dark:bg-[#0A0C13] dark:text-slate-200">
{`async fn main {
  let cli = @cac.new(name="fetcher")
  cli.command("get <url>", description="Fetch URL") |> ignore
  cli.help().version("0.1.1") |> ignore

  match cli.parse(run=false) {
    Help(text) | Version(text) => println(text)
    Matched(ctx) =>
      match ctx.command_name {
        "get" => fetch_url(ctx.require_arg("url"))
        _ => ()
      }
  }
}`}
          </pre>
          <div className="text-xs text-slate-500 dark:text-slate-400">
            显式传入 <code className="font-mono">argv=["get", "https://..."]</code> 即可在单测中零 mock 覆盖全部命令分支。
          </div>
        </div>
      )}
    </>
  );
}

export function ScrollStorySection({ onNavigate }: ScrollStorySectionProps) {
  const sectionRef = useRef<HTMLElement>(null);
  const itemRefs = useRef<Array<HTMLElement | null>>([]);
  const [scrollProgress, setScrollProgress] = useState(0);
  const [activeIndex, setActiveIndex] = useState(0);
  const [weights, setWeights] = useState<number[]>([1, 0.35, 0.2, 0.2, 0.2]);

  useEffect(() => {
    let rafId = 0;

    const handleScroll = () => {
      rafId = 0;
      const section = sectionRef.current;
      if (!section) return;
      const rect = section.getBoundingClientRect();
      const progress = computeSectionProgress(
        rect.top,
        rect.height,
        window.innerHeight,
      );
      const state = computeTimelineState(progress, CHAPTERS.length);
      setScrollProgress(state.progress);
      setActiveIndex(state.activeIndex);
      setWeights(state.weights);
    };

    const onScroll = () => {
      if (!rafId) {
        rafId = window.requestAnimationFrame(handleScroll);
      }
    };

    handleScroll();
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll, { passive: true });
    return () => {
      window.removeEventListener('scroll', onScroll);
      window.removeEventListener('resize', onScroll);
      if (rafId) window.cancelAnimationFrame(rafId);
    };
  }, []);

  const jumpToChapter = (idx: number) => {
    setActiveIndex(idx);
    const target = itemRefs.current[idx];
    if (target) {
      target.scrollIntoView({ behavior: 'smooth', block: 'center' });
    }
  };

  return (
    <section
      id="pipeline-story"
      ref={sectionRef}
      data-testid="scroll-story-section"
      data-active-chapter={activeIndex}
      className="relative scroll-mt-20 border-t border-slate-900/[0.06] py-24 sm:py-32 dark:border-white/[0.06]"
    >
      <div className="mx-auto max-w-6xl px-6">
        {/* Section opening */}
        <Reveal className="mb-16 max-w-2xl">
          <p className="text-xs font-medium tracking-wide text-indigo-600 dark:text-indigo-400">
            从原始 argv 到强类型 Context
          </p>
          <h2 className="moonset-cjk-heading font-display mt-3 text-[clamp(1.85rem,3.4vw,2.75rem)] font-bold leading-[1.15] tracking-[-0.025em] text-slate-950 dark:text-white">
            <Phrases text="把命令行解析，收束为五段清澈的节律。" />
          </h2>
        </Reveal>

        {/* 2-column sticky stage + scroll-illuminated timeline */}
        <div className="grid grid-cols-1 items-start gap-12 lg:grid-cols-[minmax(0,1.05fr)_minmax(0,0.95fr)] lg:gap-16">
          {/* Left sticky visual stage */}
          <div className="min-w-0 lg:sticky lg:top-28">
            <StageArtifact activeIndex={activeIndex} />
          </div>

          {/* Right scroll-driven timeline rail */}
          <div className="relative min-w-0 pl-8 sm:pl-10">
            <div
              aria-hidden="true"
              data-testid="timeline-base-rail"
              className="absolute top-3 bottom-3 left-[7px] w-[2px] rounded-full bg-slate-900/[0.08] dark:bg-white/[0.08]"
            />

            <div
              aria-hidden="true"
              data-testid="timeline-progress-beam"
              className="absolute top-3 left-[7px] w-[2px] origin-top rounded-full bg-gradient-to-b from-indigo-500 via-indigo-400 to-amber-400/80 transition-transform duration-150 will-change-transform"
              style={{
                height: 'calc(100% - 1.5rem)',
                transform: `scaleY(${Math.max(0.06, scrollProgress).toFixed(3)})`,
              }}
            />

            <ol className="space-y-8 sm:space-y-10">
              {CHAPTERS.map((chapter, idx) => {
                const isActive = idx === activeIndex;
                const weight = weights[idx] ?? 0.35;
                const textOpacity = 0.58 + weight * 0.42;
                const shiftY = (1 - weight) * 6;

                return (
                  <li
                    key={chapter.index}
                    ref={(el) => {
                      itemRefs.current[idx] = el;
                    }}
                    className="relative py-3 lg:py-6"
                  >
                    <button
                      type="button"
                      onClick={() => jumpToChapter(idx)}
                      aria-label={`跳转到第 ${idx + 1} 步：${chapter.title}`}
                      data-testid={`timeline-dot-${idx}`}
                      className={`absolute top-6 -left-[31px] flex h-3.5 w-3.5 items-center justify-center rounded-full border transition-all duration-200 sm:-left-[39px] ${
                        isActive
                          ? 'scale-110 border-indigo-600 bg-indigo-600 dark:border-indigo-400 dark:bg-indigo-400'
                          : 'border-slate-300 bg-[#FAFAFC] hover:border-indigo-500 dark:border-slate-700 dark:bg-[#08090E]'
                      }`}
                    />

                    <div
                      className="transition-transform duration-200 will-change-transform"
                      style={{
                        opacity: textOpacity,
                        transform: `translate3d(0, ${shiftY.toFixed(1)}px, 0)`,
                      }}
                    >
                      <button
                        type="button"
                        onClick={() => jumpToChapter(idx)}
                        className="group text-left focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-indigo-500"
                      >
                        <div className="flex items-baseline gap-3">
                          <span className="font-mono text-xs font-medium text-indigo-600 tabular-nums dark:text-indigo-400">
                            {chapter.index}
                          </span>
                          <h3 className="font-display text-xl font-semibold tracking-tight text-slate-950 transition-colors group-hover:text-indigo-600 sm:text-2xl dark:text-white dark:group-hover:text-indigo-300">
                            {chapter.title}
                          </h3>
                        </div>
                      </button>

                      <p className="mt-3 text-[0.98rem] leading-relaxed text-slate-700 dark:text-slate-300">
                        {chapter.summary}
                      </p>

                      <p className="mt-2.5 text-sm leading-relaxed text-slate-500 dark:text-slate-400">
                        {chapter.detail}
                      </p>

                      <div className="mt-4 flex items-center gap-4 text-xs">
                        <code className="font-mono text-slate-700 dark:text-slate-300">
                          {chapter.command}
                        </code>
                        <span aria-hidden="true" className="text-slate-300 dark:text-slate-700">
                          ·
                        </span>
                        <a
                          href={`#${chapter.docRoute}`}
                          onClick={(e) => {
                            e.preventDefault();
                            onNavigate(chapter.docRoute);
                          }}
                          className="font-medium text-indigo-600 underline decoration-indigo-500/35 underline-offset-4 transition-colors hover:decoration-indigo-500 dark:text-indigo-400"
                        >
                          查看手册
                        </a>
                      </div>
                    </div>
                  </li>
                );
              })}
            </ol>
          </div>
        </div>
      </div>
    </section>
  );
}
