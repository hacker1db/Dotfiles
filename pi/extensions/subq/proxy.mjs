import { execFile } from "node:child_process";
import { timingSafeEqual } from "node:crypto";
import { createServer } from "node:http";
import { Readable } from "node:stream";

const UPSTREAM = "https://api.subq.ai";
const OP_TIMEOUT_MS = 30_000;
const TOKEN = process.env.SUBQ_PROXY_TOKEN ?? "";
const OP_REF = process.env.SUBQ_OP_REF ?? "";
delete process.env.SUBQ_PROXY_TOKEN;

if (TOKEN.length < 32 || !OP_REF.startsWith("op://")) {
    process.stderr.write("[subq-proxy] missing SUBQ_PROXY_TOKEN or SUBQ_OP_REF\n");
    process.exit(2);
}

const DROP_REQUEST_HEADERS = new Set([
    "authorization",
    "host",
    "connection",
    "keep-alive",
    "proxy-authorization",
    "transfer-encoding",
    "upgrade",
    "content-length",
]);
const DROP_RESPONSE_HEADERS = new Set(["connection", "keep-alive", "transfer-encoding", "content-encoding", "content-length"]);

function readKey(signal) {
    return new Promise((resolve, reject) => {
        execFile(
            "op",
            ["read", "--no-newline", OP_REF],
            { timeout: OP_TIMEOUT_MS, signal, env: { ...process.env, OP_FORMAT: "" } },
            (err, stdout) => {
                const key = String(stdout ?? "").trim();
                if (err || !key) reject(new Error("1Password read failed"));
                else resolve(key);
            },
        );
    });
}

function authorized(header) {
    const presented = Buffer.from(String(header ?? "").replace(/^Bearer\s+/i, ""));
    const expected = Buffer.from(TOKEN);
    return presented.length === expected.length && timingSafeEqual(presented, expected);
}

function fail(res, status, message) {
    if (res.headersSent) return res.destroy();
    res.writeHead(status, { "content-type": "application/json" });
    res.end(JSON.stringify({ error: { message, type: "subq_proxy_error" } }));
}

const server = createServer(async (req, res) => {
    if (!authorized(req.headers.authorization)) return fail(res, 401, "invalid proxy token");
    if (!req.url?.startsWith("/v1/")) return fail(res, 404, "only /v1/* is proxied");

    const abort = new AbortController();
    res.on("close", () => {
        if (!res.writableFinished) abort.abort();
    });

    let key;
    try {
        key = await readKey(abort.signal);
    } catch {
        return fail(res, 502, "could not read the SubQ API key from 1Password (is op signed in?)");
    }

    const headers = {};
    for (const [name, value] of Object.entries(req.headers)) {
        if (!DROP_REQUEST_HEADERS.has(name) && value !== undefined) headers[name] = value;
    }
    headers.authorization = `Bearer ${key}`;
    key = undefined;

    const hasBody = req.method !== "GET" && req.method !== "HEAD";
    let upstream;
    try {
        upstream = await fetch(UPSTREAM + req.url, {
            method: req.method,
            headers,
            body: hasBody ? Readable.toWeb(req) : undefined,
            duplex: hasBody ? "half" : undefined,
            signal: abort.signal,
        });
    } catch {
        return fail(res, 502, "SubQ upstream request failed");
    } finally {
        delete headers.authorization;
    }

    const outHeaders = {};
    upstream.headers.forEach((value, name) => {
        if (!DROP_RESPONSE_HEADERS.has(name)) outHeaders[name] = value;
    });
    res.writeHead(upstream.status, outHeaders);
    if (!upstream.body) return res.end();
    Readable.fromWeb(upstream.body)
        .on("error", () => res.destroy())
        .pipe(res);
});

server.listen(0, "127.0.0.1", () => {
    process.stdout.write(`PORT ${server.address().port}\n`);
});

process.stdin.on("close", () => process.exit(0));
process.stdin.on("end", () => process.exit(0));
process.stdin.resume();
