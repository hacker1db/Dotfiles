import { spawn, type ChildProcess } from "node:child_process";
import { randomBytes } from "node:crypto";
import { dirname, join } from "node:path";
import { createInterface } from "node:readline";
import { fileURLToPath } from "node:url";
import type { ModelsStoreEntry, RefreshModelsContext } from "@earendil-works/pi-ai";
import { builtinProviders } from "@earendil-works/pi-ai/providers/all";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const PROVIDER_ID = "subq";
const DEFAULT_OP_REF = "op://Automation/subq/credential";
const PROXY_START_TIMEOUT_MS = 10_000;
const CATALOG_MAX_AGE_SECONDS = 24 * 60 * 60;

const CHAT_MODEL_PREFIX = "subq-savant";
const DECISION_MODEL_PREFIX = "subq-snap";

const SAVANT_COST = { input: 0.1, output: 0.5, cacheRead: 0.01, cacheWrite: 0 };

const SAVANT_THINKING = {
    off: "low",
    minimal: null,
    low: "low",
    medium: null,
    high: "high",
    max: "max",
};

const SUBQ_COMPAT = {
    maxTokensField: "max_tokens" as const,
    supportsReasoningEffort: true,
    thinkingFormat: "openai" as const,
    supportsDeveloperRole: false,
    supportsStore: false,
    supportsStrictMode: false,
    supportsUsageInStreaming: true,
};

function savantModel(id: string, name: string) {
    return {
        type: "chat" as const,
        id,
        name,
        reasoning: true,
        thinkingLevelMap: SAVANT_THINKING,
        input: ["text", "image"] as ("text" | "image")[],
        cost: SAVANT_COST,
        contextWindow: 4_000_000,
        maxTokens: 128_000,
        compat: SUBQ_COMPAT,
    };
}

function snapModel(id: string, name: string) {
    return {
        type: "classifier" as const,
        id,
        name,
        api: "typesafe-system-one",
        input: ["text"] as ("text" | "image")[],
        cost: { input: 0.04, output: 0, cacheRead: 0, cacheWrite: 0 },
        contextWindow: 393_216,
    };
}

const STATIC_SAVANT = [savantModel("subq-savant-1.4", "SubQ Savant 1.4")];
const STATIC_SNAP = [snapModel("subq-snap-1.3", "SubQ Snap 1.3")];
const STATIC_MODELS = [...STATIC_SAVANT, ...STATIC_SNAP];

function displayName(id: string): string {
    const known = STATIC_MODELS.find((m) => m.id === id);
    if (known) return known.name;
    const [, family, version] = /^subq-(savant|snap)-(.+)$/.exec(id) ?? [];
    if (!family) return id;
    const title = family === "savant" ? "SubQ Savant" : "SubQ Snap";
    return version === "latest" ? `${title} (latest)` : `${title} ${version}`;
}

function validIds(entries: ReadonlyArray<{ id?: unknown }>): string[] {
    return entries
        .map((entry) => entry.id)
        .filter((id): id is string => typeof id === "string" && /^[a-z0-9][a-z0-9._-]{0,63}$/.test(id));
}

function modelsFromIds(ids: string[]) {
    const savant = ids.filter((id) => id.startsWith(CHAT_MODEL_PREFIX));
    const snap = ids.filter((id) => id.startsWith(DECISION_MODEL_PREFIX));
    return [
        ...(savant.length ? savant.map((id) => savantModel(id, displayName(id))) : STATIC_SAVANT),
        ...(snap.length ? snap.map((id) => snapModel(id, displayName(id))) : STATIC_SNAP),
    ];
}

function startProxy(token: string, opRef: string): Promise<{ child: ChildProcess; port: number }> {
    const here = dirname(fileURLToPath(import.meta.url));
    const child = spawn(process.execPath, [join(here, "proxy.mjs")], {
        env: { ...process.env, SUBQ_PROXY_TOKEN: token, SUBQ_OP_REF: opRef },
        stdio: ["pipe", "pipe", "ignore"],
        detached: true,
    });
    child.unref();
    (child.stdin as unknown as { unref?: () => void })?.unref?.();

    return new Promise((resolve, reject) => {
        const timer = setTimeout(() => {
            child.kill();
            reject(new Error("proxy did not start"));
        }, PROXY_START_TIMEOUT_MS);
        child.once("exit", (code) => {
            clearTimeout(timer);
            reject(new Error(`proxy exited (${code})`));
        });
        child.once("error", (err) => {
            clearTimeout(timer);
            reject(err);
        });
        createInterface({ input: child.stdout! }).once("line", (line) => {
            const port = Number(/^PORT (\d+)$/.exec(line)?.[1]);
            clearTimeout(timer);
            (child.stdout as unknown as { unref?: () => void })?.unref?.();
            if (port > 0) resolve({ child, port });
            else reject(new Error("proxy sent an invalid port"));
        });
    });
}

const systemOneProvider = builtinProviders().find((p: { id: string }) => p.id === "typesafe");
const systemOneClassify: any = (model: any, context: any, options: any) => {
    if (!systemOneProvider?.classify) throw new Error("Pi's System One classifier is unavailable");
    return systemOneProvider.classify(model, context, options);
};

export default async function subq(pi: ExtensionAPI) {
    const opRef = process.env.SUBQ_OP_REF?.trim() || DEFAULT_OP_REF;
    const token = randomBytes(32).toString("hex");

    let proxy: { child: ChildProcess; port: number };
    try {
        proxy = await startProxy(token, opRef);
    } catch (err) {
        console.warn(`[subq] provider disabled: ${(err as Error).message}`);
        return;
    }
    const stopProxy = () => {
        process.off("exit", stopProxy);
        proxy.child.stdin?.destroy();
        proxy.child.kill();
    };
    process.once("exit", stopProxy);
    pi.on("session_shutdown", async () => stopProxy());

    const baseUrl = `http://127.0.0.1:${proxy.port}/v1`;

    pi.registerProvider(PROVIDER_ID, {
        name: "SubQ",
        baseUrl,
        api: "openai-completions",
        apiKey: token,
        authHeader: true,
        models: STATIC_MODELS,
        classifiers: { "typesafe-system-one": { classify: systemOneClassify } },

        async refreshModels(context: RefreshModelsContext) {
            const saved = modelsFromIds(validIds(context.stored?.models ?? []));
            const age = Date.now() / 1000 - (context.stored?.checkedAt ?? 0);
            const fresh = context.stored !== undefined && age >= 0 && age < CATALOG_MAX_AGE_SECONDS;
            if (!context.allowNetwork || (fresh && !context.force)) return saved;
            try {
                const res = await fetch(`${baseUrl}/models`, {
                    headers: { Authorization: `Bearer ${token}` },
                    signal: context.signal,
                });
                if (!res.ok) return saved;
                const body = (await res.json()) as { data?: Array<{ id?: unknown }> };
                const ids = validIds(body.data ?? []);
                await context.publish({
                    persist: {
                        models: ids.map((id) => ({ id, name: displayName(id) })) as unknown as ModelsStoreEntry["models"],
                        checkedAt: Math.floor(Date.now() / 1000),
                    },
                });
                return modelsFromIds(ids);
            } catch {
                return saved;
            }
        },
    });
}
