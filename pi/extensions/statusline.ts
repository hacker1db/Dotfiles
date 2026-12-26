import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { truncateToWidth } from "@earendil-works/pi-tui";

const ESC = "\x1b";
const RED = `${ESC}[0;31m`;
const GREEN = `${ESC}[0;32m`;
const YELLOW = `${ESC}[0;33m`;
const MAGENTA = `${ESC}[0;35m`;
const CYAN = `${ESC}[0;36m`;
const DIM = `${ESC}[2m`;
const RESET = `${ESC}[0m`;

const SEP = `${DIM}│${RESET}`;
const ICON_BRANCH = `${GREEN}\u{E725}${RESET}`;
const ICON_CONTEXT = `${MAGENTA}\u{F09D1}${RESET}`;
const ICON_COST = `${GREEN}\u{F155}${RESET}`;
const ICON_STYLE = `${CYAN}\u{F03D8}${RESET}`;
const ICON_LINES = `${CYAN}\u{F440}${RESET}`;

function modelIcon(name: string): string {
    if (/fable|mythos/i.test(name)) return `${MAGENTA}\u{F05DA}${RESET}`;
    if (/opus/i.test(name)) return `${MAGENTA}\u{F01E5}${RESET}`;
    if (/sonnet/i.test(name)) return `${CYAN}\u{F075A}${RESET}`;
    if (/haiku/i.test(name)) return `${GREEN}\u{F0735}${RESET}`;
    return `${DIM}\u{F06A9}${RESET}`;
}

function bar(remaining: number): string {
    const width = 5;
    const filled = Math.max(0, Math.min(width, Math.floor((remaining * width) / 100)));
    const color = remaining > 50 ? GREEN : remaining > 20 ? YELLOW : RED;
    return `${color}${"━".repeat(filled)}${"╌".repeat(width - filled)}${RESET}`;
}

function compact(n: number): string {
    if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(1).replace(/\.0$/, "")}M`;
    if (n >= 1000) return `${Math.floor(n / 1000)}K`;
    return String(n);
}

interface Totals {
    cost: number;
    added: number;
    removed: number;
}

function totals(ctx: ExtensionContext): Totals {
    const t: Totals = { cost: 0, added: 0, removed: 0 };
    const writeArgs = new Map<string, string>();

    for (const entry of ctx.sessionManager.getBranch()) {
        if (entry.type !== "message") continue;
        const msg = entry.message as any;
        if (msg.role === "assistant") {
            t.cost += msg.usage?.cost?.total ?? 0;
            for (const block of msg.content ?? []) {
                if (block?.type === "toolCall" && block.name === "write" && typeof block.arguments?.content === "string") {
                    writeArgs.set(block.id, block.arguments.content);
                }
            }
        } else if (msg.role === "toolResult" && !msg.isError) {
            if (msg.toolName === "edit" && typeof msg.details?.patch === "string") {
                let inHunk = false;
                for (const line of msg.details.patch.split("\n")) {
                    if (line.startsWith("diff ")) inHunk = false;
                    else if (line.startsWith("@@")) inHunk = true;
                    else if (inHunk && line.startsWith("+")) t.added++;
                    else if (inHunk && line.startsWith("-")) t.removed++;
                }
            } else if (msg.toolName === "write") {
                const content = writeArgs.get(msg.toolCallId);
                if (content) t.added += content.split("\n").length;
            }
        }
    }
    return t;
}

function plain(text: string): string {
    return text.replace(/[\u0000-\u001f\u007f-\u009f]/g, "");
}

function render(width: number, ctx: ExtensionContext, rawBranch: string | null, thinking: string): string {
    const parts: string[] = [];
    const add = (s: string) => parts.push(s);

    const model = plain(ctx.model?.name ?? ctx.model?.id ?? "no model");
    const branch = rawBranch === null ? null : plain(rawBranch);
    const identity = /opus/i.test(model) ? "" : `${modelIcon(model)} ${MAGENTA}${model}${RESET}`;

    const t = totals(ctx);
    add(`${ICON_COST} ${DIM}$${t.cost.toFixed(2)}${RESET}`);
    if (t.added || t.removed) add(`${ICON_LINES} ${GREEN}+${t.added}${RESET}/${RED}-${t.removed}${RESET}`);

    const usage = ctx.getContextUsage();
    if (usage) {
        const usedPct = usage.percent ?? 0;
        const remaining = Math.max(0, Math.round(100 - usedPct));
        const used = usage.tokens === null ? "?" : compact(usage.tokens);
        add(`${ICON_CONTEXT} ${bar(remaining)} ${remaining}% ${DIM}(${used})${RESET}`);
    }

    if (width > 160 && ctx.model?.reasoning) add(`${ICON_STYLE} ${DIM}${thinking}${RESET}`);

    let line = [identity, ...parts].filter(Boolean).join(` ${SEP} `);
    if (width > 120) line = `${ICON_BRANCH} ${GREEN}${branch ?? "no-git"}${RESET} ${SEP} ${line}`;
    return truncateToWidth(line, width);
}

export default function (pi: ExtensionAPI) {
    let enabled = true;

    const install = (ctx: ExtensionContext) => {
        if (!ctx.hasUI) return;
        if (!enabled) return ctx.ui.setFooter(undefined);
        ctx.ui.setFooter((tui, _theme, footerData) => {
            const unsub = footerData.onBranchChange(() => tui.requestRender());
            return {
                dispose: unsub,
                invalidate() {},
                render: (width: number) => [render(width, ctx, footerData.getGitBranch(), pi.getThinkingLevel())],
            };
        });
    };

    pi.on("session_start", async (_event, ctx) => install(ctx));

    pi.registerCommand("statusline", {
        description: "Toggle the Claude Code-style footer",
        handler: async (_args, ctx) => {
            enabled = !enabled;
            install(ctx);
            ctx.ui.notify(enabled ? "Claude Code-style footer on" : "Built-in footer restored", "info");
        },
    });
}
