// Sends a steady stream of requests and records every result, so a drill ends in
// numbers instead of "it looked fine".
//   usage: node drills/probe.mjs <base url> <seconds> <out.csv>
import { writeFileSync } from "node:fs";

const [base, seconds, out] = process.argv.slice(2);
const rows = [];
const t0 = Date.now();

async function hit(name, path, options) {
  const at = Date.now();
  let status, note = "";
  try {
    const res = await fetch(base + path, { ...options, signal: AbortSignal.timeout(10_000) });
    status = res.status;
    if (name === "ready") note = (await res.json().catch(() => ({}))).version ?? "";
    else await res.arrayBuffer();
  } catch (error) {
    status = error.name === "TimeoutError" ? "timeout" : "neterr";
  }
  rows.push({ t: ((at - t0) / 1000).toFixed(1), name, status, ms: Date.now() - at, note });
}

// One task to update, so writes are tested as well as reads.
const json = { "content-type": "application/json" };
const task = await (await fetch(base + "/api/tasks", { method: "POST", headers: json, body: JSON.stringify({ title: "probe" }) })).json();

let n = 0;
const pending = [];
const timer = setInterval(() => {
  n++;
  pending.push(hit("read", "/api/tasks"));
  if (n % 2 === 0) pending.push(hit("write", `/api/tasks/${task.id}`, { method: "PATCH", headers: json, body: JSON.stringify({ completed: n % 4 === 0 }) }));
  if (n % 4 === 0) pending.push(hit("page", "/"), hit("ready", "/api/ready"));
}, 250);

await new Promise((resolve) => setTimeout(resolve, Number(seconds) * 1000));
clearInterval(timer);
await Promise.all(pending);
await fetch(`${base}/api/tasks/${task.id}`, { method: "DELETE" }).catch(() => {});

rows.sort((a, b) => a.t - b.t);
writeFileSync(out, "seconds,check,status,ms,version\n" + rows.map((r) => `${r.t},${r.name},${r.status},${r.ms},${r.note}`).join("\n") + "\n");

console.log(`${rows.length} requests in ${seconds}s`);
for (const name of ["read", "write", "page", "ready"]) {
  const mine = rows.filter((r) => r.name === name);
  const bad = mine.filter((r) => !(r.status >= 200 && r.status < 300));
  const ms = mine.map((r) => r.ms).sort((a, b) => a - b);
  const codes = [...new Set(bad.map((r) => r.status))].join("/");
  console.log(`  ${name.padEnd(6)} ${String(mine.length).padStart(5)} sent  ${String(bad.length).padStart(4)} failed ${codes && `(${codes}, from ${bad[0].t}s to ${bad.at(-1).t}s)`}  p50 ${ms[Math.floor(ms.length * 0.5)]}ms  p95 ${ms[Math.floor(ms.length * 0.95)]}ms`);
}
const versions = rows.filter((r) => r.note).reduce((m, r) => ((m[r.note] ??= [r.t, r.t])[1] = r.t, m), {});
for (const [v, [a, b]] of Object.entries(versions)) console.log(`  version ${v} answered from ${a}s to ${b}s`);
