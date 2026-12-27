#!/usr/bin/env node
// Run from packages/imba, optionally against a second checkout or a saved
// copy of dist/compiler.cjs. Use the same sources and options for both.
//   node profiling/benchmark-compiler.mjs --baseline ../old/src/compiler/compiler.mjs
//   node profiling/benchmark-compiler.mjs --baseline /tmp/before/compiler.cjs --compiler dist/compiler.cjs
//   node profiling/benchmark-compiler.mjs --sourcemap profiling/*.imba
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import path from "node:path";
import { performance } from "node:perf_hooks";
import { fileURLToPath, pathToFileURL } from "node:url";
import { parseArgs } from "node:util";

const root = fileURLToPath(new URL("..", import.meta.url));
const { values, positionals } = parseArgs({
  options: {
    baseline: { type: "string" },
    compiler: { type: "string" },
    sourcemap: { type: "boolean" },
    tsc: { type: "boolean" },
    runs: { type: "string", default: "9" },
    warmup: { type: "string", default: "4" },
  },
  allowPositionals: true,
});
const runs = Number(values.runs);
const warmup = Number(values.warmup);
if (!Number.isInteger(runs) || runs < 1 || !Number.isInteger(warmup) || warmup < 0) {
  throw new Error("Use a positive run count and a nonnegative warmup count");
}
const files = positionals.length
  ? positionals
  : execFileSync("git", ["ls-files", "-z", "--", "*.imba"], {
      cwd: root,
      encoding: "utf8",
    }).split("\0").filter(Boolean).map((file) => path.join(root, file));
if (!files.length) throw new Error("No Imba sources found");
const inputs = files.map((file) => ({
  sourcePath: path.relative(root, file),
  code: readFileSync(file, "utf8"),
}));

async function load(file) {
  const url = file ? pathToFileURL(file) : new URL("../src/compiler/compiler.mjs", import.meta.url);
  const mod = await import(url);
  const { compile } = mod.default || mod;
  return ({ sourcePath, code }) => {
    // Directives in the source can modify the options.
    const options = { sourcePath, config: {} };
    if (values.sourcemap) options.sourcemap = true;
    if (values.tsc) options.platform = "tsc";
    return compile(code, options);
  };
}

const current = await load(values.compiler);
const baseline = values.baseline && await load(values.baseline);
const compilers = baseline ? [baseline, current] : [current];
const samples = new Map(compilers.map((compile) => [compile, []]));

// Include negative fixtures. Check the locations as well as the message.
function output(result) {
  const { js, css, rawResult, sourcemap, locs, sourceId, universal } = result;
  const diagnostics = result.diagnostics.map(({ source, severity, message, range }) =>
    [source, severity, message, range?.start?.offset, range?.end?.offset]);
  return { js, css, rawResult, sourcemap, locs, sourceId, universal, diagnostics };
}

if (baseline) {
  for (const input of inputs) {
    assert.deepEqual(output(current(input)), output(baseline(input)), input.sourcePath);
  }
  console.log("Generated code, mappings, spans and diagnostics match.");
}

let expected;
function pass(compile) {
  let chars = 0;
  let diagnostics = 0;
  const start = performance.now();
  for (const input of inputs) {
    const result = compile(input);
    chars += (result.js?.length || 0) + (result.css?.length || 0);
    diagnostics += result.diagnostics.length;
  }
  const elapsed = performance.now() - start;
  expected ??= { chars, diagnostics };
  assert.deepEqual({ chars, diagnostics }, expected, "Output changed during timing");
  return elapsed;
}

// Alternate the order and rotate the input list between passes. All file
// reads, module loading and output comparisons are outside the timers.
for (let i = -warmup; i < runs; i++) {
  for (const compile of compilers) {
    const elapsed = pass(compile);
    if (i >= 0) samples.get(compile).push(elapsed);
  }
  compilers.reverse();
  inputs.push(inputs.shift());
}

function median(compile) {
  const sorted = samples.get(compile).sort((a, b) => a - b);
  return (sorted[Math.floor((runs - 1) / 2)] + sorted[Math.floor(runs / 2)]) / 2;
}

const after = median(current);
const mode = [values.tsc && "TypeScript", values.sourcemap && "source maps"].filter(Boolean).join(" + ") || "default";
console.log(`${process.version} · ${files.length} files · ${runs} measured passes · ${mode}`);
console.log(`${expected.chars} JS + CSS characters · ${expected.diagnostics} diagnostics per pass`);
console.log(`Current median ${after.toFixed(2)} ms per pass`);
if (baseline) {
  const before = median(baseline);
  console.log(`Baseline median ${before.toFixed(2)} ms per pass`);
  console.log(`Time saved ${((1 - after / before) * 100).toFixed(1)}% · Throughput change ${((before / after - 1) * 100).toFixed(1)}%`);
}
