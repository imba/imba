#!/usr/bin/env node
// Run from packages/imba. By default, time every tracked .imba file in this
// package. Use the same files and Node version for both checkouts, e.g.
//   node profiling/benchmark-lexer.mjs --lexer ../old/src/compiler/lexer.mjs
//   node profiling/benchmark-lexer.mjs
//   node profiling/benchmark-lexer.mjs profiling/sample-tag-heavy.imba
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import path from "node:path";
import { performance } from "node:perf_hooks";
import { fileURLToPath, pathToFileURL } from "node:url";
import { parseArgs } from "node:util";
import { Compilation } from "../src/compiler/compilation.mjs";

const root = fileURLToPath(new URL("..", import.meta.url));
const { values, positionals } = parseArgs({
  options: { lexer: { type: "string" } },
  allowPositionals: true,
});
const moduleURL = values.lexer
  ? pathToFileURL(values.lexer)
  : new URL("../src/compiler/lexer.mjs", import.meta.url);
const { Lexer } = await import(moduleURL);
const lexer = new Lexer();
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

// Compilation.tokenize also runs the rewriter. Call the lexer directly and
// give each pass fresh options, since source directives can change them.
function pass() {
  let tokens = 0;
  for (const { code, sourcePath } of inputs) {
    const options = { sourcePath, config: {} };
    const script = new Compilation(code, options);
    lexer.reset();
    tokens += lexer.tokenize(code, options, script).length;
  }
  return tokens;
}

const tokens = pass();
function batch() {
  let passes = 0;
  const start = performance.now();
  do {
    if (pass() !== tokens) throw new Error("Inconsistent token count");
    passes++;
  } while (performance.now() - start < 200);
  return (performance.now() - start) / passes;
}

for (let i = 0; i < 3; i++) batch();
const times = Array.from({ length: 9 }, batch).sort((a, b) => a - b);
const median = times[Math.floor(times.length / 2)];
console.log(`${process.version} · ${files.length} files · ${tokens} tokens per pass`);
console.log(`Median ${median.toFixed(3)} ms per pass · ${(tokens / median / 1000).toFixed(2)} million tokens/s`);
