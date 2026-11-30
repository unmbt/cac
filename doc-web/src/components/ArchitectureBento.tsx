import { ArrowRight, ArrowUpRight } from 'lucide-react';
import { Phrases, Reveal, SpotlightCard, useCountUp, useInView } from './motion';

interface ArchitectureBentoProps {
  onNavigate: (route: string) => void;
}

const CARD_BASE =
  'flex flex-col justify-between rounded-2xl border border-slate-900/[0.08] bg-white/75 p-7 dark:border-white/[0.08] dark:bg-[#10121C]/75';

function CoreStats() {
  const [ref, inView] = useInView<HTMLDivElement>({ threshold: 0.4 });
  const targets = useCountUp(4, inView, 900);
  const packages = useCountUp(2, inView, 800);

  return (
    <div
      ref={ref}
      className="mt-8 grid grid-cols-3 gap-6 border-t border-slate-900/[0.07] pt-6 font-mono tabular-nums dark:border-white/[0.07]"
    >
      <div>
        <div className="text-2xl font-semibold text-slate-950 dark:text-white">
          0<span className="ml-1 text-base text-slate-500 dark:text-slate-400">Deps</span>
        </div>
        <div className="mt-1 font-sans text-xs text-slate-500 dark:text-slate-400">仅依赖 moonbitlang/core</div>
      </div>
      <div>
        <div className="text-2xl font-semibold text-slate-950 dark:text-white">
          {targets}
          <span className="ml-1 text-base text-slate-500 dark:text-slate-400">Targets</span>
        </div>
        <div className="mt-1 font-sans text-xs text-slate-500 dark:text-slate-400">Native · Wasm · Wasm-GC · JS</div>
      </div>
      <div>
        <div className="text-2xl font-semibold text-slate-950 dark:text-white">
          {packages}
          <span className="ml-1 text-base text-slate-500 dark:text-slate-400">Packages</span>
        </div>
        <div className="mt-1 font-sans text-xs text-slate-500 dark:text-slate-400">unmbt/cac 与 unmbt/cac/mri</div>
      </div>
    </div>
  );
}

function CardLink({ label, route, onNavigate }: { label: string; route: string; onNavigate: (route: string) => void }) {
  return (
    <a
      href={`#${route}`}
      onClick={(e) => {
        e.preventDefault();
        onNavigate(route);
      }}
      className="group/link inline-flex items-center gap-1 text-xs font-medium text-indigo-600 dark:text-indigo-400"
    >
      {label}
      <ArrowRight className="h-3.5 w-3.5 transition-transform duration-200 group-hover/link:translate-x-0.5" />
    </a>
  );
}

export function ArchitectureBento({ onNavigate }: ArchitectureBentoProps) {
  return (
    <section
      id="engineering-bento"
      className="relative scroll-mt-20 border-t border-slate-900/[0.06] py-24 sm:py-32 dark:border-white/[0.06]"
    >
      <div className="mx-auto max-w-6xl px-5 sm:px-6">
        <Reveal className="mb-14 flex flex-col justify-between gap-6 sm:flex-row sm:items-end">
          <div className="max-w-xl">
            <p className="text-xs font-medium tracking-wide text-indigo-600 dark:text-indigo-400">
              规格驱动 · 真实检验
            </p>
            <h2 className="moonset-cjk-heading font-display mt-3 text-[clamp(1.85rem,3.2vw,2.65rem)] font-bold leading-[1.15] tracking-[-0.025em] text-slate-950 dark:text-white">
              <Phrases text="先有契约，后有实现。" />
            </h2>
          </div>

          <a
            href="#/docs/sdd"
            onClick={(e) => {
              e.preventDefault();
              onNavigate('/docs/sdd');
            }}
            className="group inline-flex shrink-0 items-center gap-1.5 text-sm font-medium text-slate-700 underline decoration-slate-900/20 underline-offset-4 transition-colors hover:text-indigo-600 hover:decoration-indigo-500 dark:text-slate-300 dark:decoration-white/20 dark:hover:text-indigo-300"
          >
            查阅完整 SDD 规格文档
            <ArrowUpRight className="h-4 w-4 transition-transform duration-200 group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
          </a>
        </Reveal>

        {/* Asymmetric bento grid */}
        <div className="grid grid-cols-1 gap-5 md:grid-cols-3">
          <SpotlightCard className={`${CARD_BASE} md:col-span-2`}>
            <div>
              <div className="text-xs text-slate-500 dark:text-slate-400">01. 轻量与跨后端 · Zero Dependencies</div>
              <h3 className="font-display mt-2.5 text-xl font-semibold tracking-tight text-slate-950 dark:text-white">
                零第三方依赖，一次编写全后端一致运行
              </h3>
              <p className="mt-2.5 max-w-xl text-sm leading-relaxed text-slate-600 dark:text-slate-400">
                仅依赖 <code className="font-mono text-xs text-slate-800 dark:text-slate-200">moonbitlang/core</code>，通过{' '}
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">moon check --target all</code>{' '}
                全目标验证；已在 <code className="font-mono text-xs text-slate-800 dark:text-slate-200">moon-bump</code>、
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">moon-taze</code> 与{' '}
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">moonset</code> 等真实 CLI 工具中稳定服役。
              </p>
            </div>
            <CoreStats />
          </SpotlightCard>

          <SpotlightCard className={CARD_BASE} delay={80}>
            <div>
              <div className="text-xs text-slate-500 dark:text-slate-400">02. 清晰定位 · 互补选择</div>
              <h3 className="font-display mt-2.5 text-xl font-semibold tracking-tight text-slate-950 dark:text-white">
                与 core/argparse 各擅胜场
              </h3>
              <p className="mt-2.5 text-sm leading-relaxed text-slate-600 dark:text-slate-400">
                面向习惯 Vite / Vitest / cac 链式风格的开发者，原生支持{' '}
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">--flag [val]</code>、点路径嵌套与{' '}
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">Json</code> 模式匹配，与标准库{' '}
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">argparse</code> 互为补充。
              </p>
            </div>
            <div className="mt-6 border-t border-slate-900/[0.07] pt-4 dark:border-white/[0.07]">
              <CardLink label="查看详细选型对比" route="/docs/design" onNavigate={onNavigate} />
            </div>
          </SpotlightCard>

          <SpotlightCard className={CARD_BASE} delay={60}>
            <div>
              <div className="text-xs text-slate-500 dark:text-slate-400">03. 契约先行 · Agent Skill 内置</div>
              <h3 className="font-display mt-2.5 text-xl font-semibold tracking-tight text-slate-950 dark:text-white">
                SDD 契约与 AI Agent 参考手册
              </h3>
              <p className="mt-2.5 text-sm leading-relaxed text-slate-600 dark:text-slate-400">
                以 <code className="font-mono text-xs text-slate-800 dark:text-slate-200">cac_spec.mbt</code> 与{' '}
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">mri_spec.mbt</code> 固化公开契约，并随仓附带符合规范的{' '}
                <code className="font-mono text-xs text-slate-800 dark:text-slate-200">skills/unmbt-cac</code> 场景速查。
              </p>
            </div>
            <div className="mt-6 border-t border-slate-900/[0.07] pt-4 dark:border-white/[0.07]">
              <CardLink label="浏览 Agent Skill 指南" route="/docs/skills/unmbt-cac" onNavigate={onNavigate} />
            </div>
          </SpotlightCard>

          <SpotlightCard className={`${CARD_BASE} md:col-span-2`} delay={140}>
            <div>
              <div className="text-xs text-slate-500 dark:text-slate-400">04. 模块边界 · 两层解耦架构</div>
              <h3 className="font-display mt-2.5 text-xl font-semibold tracking-tight text-slate-950 dark:text-white">
                高层声明式路由与底层分词引擎分离
              </h3>
              <p className="mt-2.5 text-sm leading-relaxed text-slate-600 dark:text-slate-400">
                需要完整子命令、校验与帮助生成时引入 <code className="font-mono text-xs">unmbt/cac</code>；只需极简 argv 分词、短参组合与点路径展开时可直接单独引入{' '}
                <code className="font-mono text-xs">unmbt/cac/mri</code>。
              </p>
            </div>

            <div className="mt-6 rounded-xl border border-slate-900/[0.06] bg-slate-50/85 p-4 font-mono text-xs dark:border-white/[0.06] dark:bg-[#0A0C13]">
              <div className="flex flex-wrap items-center gap-x-2.5 gap-y-2 text-slate-800 dark:text-slate-200">
                <span className="text-slate-500 dark:text-slate-400">your-cli</span>
                <span aria-hidden="true" className="text-slate-400 dark:text-slate-600">→</span>
                <span className="text-indigo-600 dark:text-indigo-400">unmbt/cac</span>
                <span className="text-slate-500 dark:text-slate-400">(dsl · command · context · help)</span>
                <span aria-hidden="true" className="text-slate-400 dark:text-slate-600">→</span>
                <span>unmbt/cac/mri</span>
                <span aria-hidden="true" className="text-slate-400 dark:text-slate-600">→</span>
                <span className="text-slate-500 dark:text-slate-400">core</span>
              </div>
              <div className="mt-3 flex flex-wrap items-center justify-between gap-2 border-t border-slate-900/[0.06] pt-2.5 text-[11px] text-slate-500 dark:border-white/[0.06] dark:text-slate-400">
                <span>npx skills add unmbt/cac</span>
                <span>0 exit() · 100% 同步纯解析</span>
              </div>
            </div>
          </SpotlightCard>
        </div>

        {/* Closing calm CTA strip */}
        <Reveal className="mt-20 flex flex-col items-start justify-between gap-6 border-t border-slate-900/[0.08] pt-14 sm:flex-row sm:items-center dark:border-white/[0.08]">
          <div>
            <h3 className="moonset-cjk-heading font-display text-2xl font-bold tracking-tight text-slate-950 dark:text-white">
              <Phrases text="命令清晰，参数自明；轻舟已过，无冗无赘。" />
            </h3>
            <p className="mt-2 text-sm text-slate-600 dark:text-slate-400">
              从五分钟快速上手到完整 SDD 错误矩阵与 Agent Skill 参考手册，全部文档皆可在线检索。
            </p>
          </div>

          <div className="flex shrink-0 items-center gap-5">
            <a
              href="#/docs/skills/mri-standalone"
              onClick={(e) => {
                e.preventDefault();
                onNavigate('/docs/skills/mri-standalone');
              }}
              className="text-sm font-medium whitespace-nowrap text-slate-600 transition-colors hover:text-slate-950 dark:text-slate-400 dark:hover:text-white"
            >
              了解独立 mri
            </a>
            <a
              href="#/docs/quickstart"
              onClick={(e) => {
                e.preventDefault();
                onNavigate('/docs/quickstart');
              }}
              className="group inline-flex h-10 shrink-0 items-center gap-1.5 rounded-xl bg-slate-950 px-5 text-sm font-medium whitespace-nowrap text-white transition-[background-color,transform] duration-200 hover:-translate-y-px hover:bg-slate-800 dark:bg-white dark:text-slate-950 dark:hover:bg-slate-200"
            >
              进入文档中心
              <ArrowRight className="h-4 w-4 transition-transform duration-200 group-hover:translate-x-0.5" />
            </a>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
