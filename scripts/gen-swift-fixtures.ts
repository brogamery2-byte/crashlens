// Generates iOS parity fixtures from the TypeScript analyzer and AI helpers.
// Run: npx esbuild scripts/gen-swift-fixtures.ts --bundle --platform=node --format=esm --outfile=/tmp/gen-swift-fixtures.mjs && node /tmp/gen-swift-fixtures.mjs
import { mkdirSync, writeFileSync } from 'node:fs';
import {
  analyze, normalizeLog, parseFrames, reduceLog, score, SAMPLES,
} from '../src/analyzer/index.js';
import {
  BASE_URL_PRESETS, SYSTEM_PROMPT, buildPayload, buildRequest, describeRedactions, parseResponse,
  redact, splitThinking, validateConfig,
} from '../src/ai/index.js';
import type { AiConfig } from '../src/ai/index.js';

function clean(v: unknown): unknown {
  if (Array.isArray(v)) return v.map(clean);
  if (v && typeof v === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, val] of Object.entries(v as Record<string, unknown>)) {
      if (val === null || val === undefined) continue;
      out[k] = clean(val);
    }
    return out;
  }
  return v;
}

function compact(r: ReturnType<typeof analyze>) {
  if (!r) return null;
  const { lines: _lines, ...rest } = r;
  return clean(rest);
}

const extraCases: [string, string][] = [
  ['Python ZeroDivisionError', 'Traceback (most recent call last):\n  File "calc.py", line 7, in <module>\n    ratio = total / count\nZeroDivisionError: division by zero\n'],
  ['Python PermissionError', 'Traceback (most recent call last):\n  File "a.py", line 1, in <module>\nPermissionError: [Errno 13] Permission denied: \'/etc/hosts\'\n'],
  ['Python MemoryError', 'Traceback (most recent call last):\n  File "a.py", line 1, in <module>\nMemoryError\n'],
  ['Python RecursionError', 'Traceback (most recent call last):\n  File "a.py", line 3, in f\n    return f()\nRecursionError: maximum recursion depth exceeded\n'],
  ['Python JSONDecodeError', 'Traceback (most recent call last):\n  File "a.py", line 2, in <module>\n    data = json.loads(text)\njson.decoder.JSONDecodeError: Expecting value: line 1 column 1 (char 0)\n'],
  ['Python ConnectionRefusedError', 'Traceback (most recent call last):\n  File "a.py", line 4, in <module>\nConnectionRefusedError: [Errno 111] Connection refused\n'],
  ['Java NumberFormatException', 'Exception in thread "main" java.lang.NumberFormatException: For input string: "abc"\n\tat com.a.B.c(B.java:1)\n'],
  ['Java ConcurrentModificationException', 'java.util.ConcurrentModificationException\n\tat java.base/java.util.ArrayList$Itr.checkForComodification(ArrayList.java:1096)\n'],
  ['Java DateTimeParseException', 'java.time.format.DateTimeParseException: Text \'2024-13-40\' could not be parsed\n\tat java.base/java.time.format.DateTimeFormatter.parseResolved0(DateTimeFormatter.java:1995)\n'],
  ['Node ENOENT', 'Error: ENOENT: no such file or directory, open \'/app/config.json\'\n    at Object.openSync (node:fs:573:18)\n'],
  ['Node EADDRINUSE', 'Error: listen EADDRINUSE: address already in use :::3000\n    at Server.setupListenHandle (node:net:1839:16)\n'],
  ['Node ECONNREFUSED', 'Error: connect ECONNREFUSED 127.0.0.1:5432\n    at TCPConnectWrap.afterConnect (node:net:1635:16)\n'],
  ['CORS blocked request', "Access to fetch at 'https://api.example.com/data' from origin 'http://localhost:3000' has been blocked by CORS policy: No 'Access-Control-Allow-Origin' header is present on the requested resource.\n"],
  ['Fetch failed', 'TypeError: Failed to fetch\n    at load (/app/src/api.js:12:9)\n'],
  ['X is not a function', 'TypeError: user.save is not a function\n    at handleSave (/app/src/user.js:30:11)\n'],
  ['Git not a repository', 'fatal: not a git repository (or any of the parent directories): .git\n'],
  ['Git branch without upstream', 'fatal: The current branch feature has no upstream branch.\nTo push the current branch and set the remote as upstream, use\n\n    git push --set-upstream origin feature\n'],
  ['iOS uncaught exception', "*** Terminating app due to uncaught exception 'NSInvalidArgumentException', reason: '-[__NSCFString objectForKey:]: unrecognized selector sent to instance 0x600001234567'\n"],
  ['Swift fatal error', 'Swift/ContiguousArrayBuffer.swift:690: Fatal error: Index out of range\n'],
  ['iOS EXC_BAD_ACCESS crash', 'Exception Type:  EXC_BAD_ACCESS (SIGSEGV)\nException Subtype: KERN_INVALID_ADDRESS at 0x0000000000000010\n'],
  ['git merge conflict', 'Auto-merging app.js\nCONFLICT (content): Merge conflict in app.js\nAutomatic merge failed; fix conflicts and then commit the result.\n'],
  ['git detached HEAD', "Note: switching to 'abc123'.\n\nYou are in 'detached HEAD' state. You can look around, make experimental changes.\n"],
  ['node ERR_REQUIRE_ESM', "Error [ERR_REQUIRE_ESM]: require() of ES Module /app/node_modules/chalk/source/index.js from /app/index.js not supported.\n"],
  ['node import outside module', 'SyntaxError: Cannot use import statement outside a module\n    at wrapSafe (node:internal/modules/cjs/loader:1281:20)\n'],
  ['npm ERESOLVE', 'npm ERR! code ERESOLVE\nnpm ERR! ERESOLVE unable to resolve dependency tree\nnpm ERR! Found: react@19.0.0\n'],
  ['npm EACCES', 'npm ERR! code EACCES\nnpm ERR! syscall mkdir\nnpm ERR! path /usr/lib/node_modules\nnpm ERR! errno -13\n'],
  ['TypeScript TS2304', "src/app.ts(12,5): error TS2304: Cannot find name 'foo'.\n"],
  ['C missing header', 'main.c:1:10: fatal error: foo.h: No such file or directory\n    1 | #include <foo.h>\ncompilation terminated.\n'],
  ['C undeclared', "main.c: In function 'main':\nmain.c:5:3: error: 'x' undeclared (first use in this function)\n"],
  ['Forge mod loading', 'net.minecraftforge.fml.ModLoadingException: Mod examplemod requires forge 52.0.0 or above\n\tat net.minecraftforge.fml.ModLoader.gatherAndInitializeMods(ModLoader.java:100)\nMinecraft 1.21.1\n'],
  ['OpenGL / GLFW', '[Render thread/ERROR]: GLFW error 65542: WGL: The driver does not appear to support OpenGL\nMinecraft 1.21.1\n'],
  ['Paper plugin', "[Server thread/ERROR]: Could not load 'plugins/Foo.jar' in folder 'plugins'\norg.bukkit.plugin.UnknownDependencyException: Bar\n\tat org.bukkit.plugin.SimplePluginManager.loadPlugin(SimplePluginManager.java:300)\n"],
  ['Python AttributeError', 'Traceback (most recent call last):\n  File "a.py", line 2, in <module>\n    x.foo()\nAttributeError: \'NoneType\' object has no attribute \'foo\'\n'],
  ['Python ImportError', "Traceback (most recent call last):\n  File \"a.py\", line 1, in <module>\nImportError: cannot import name 'Foo' from 'bar' (/x/bar.py)\n"],
  ['Python FileNotFoundError', "Traceback (most recent call last):\n  File \"a.py\", line 4, in <module>\nFileNotFoundError: [Errno 2] No such file or directory: 'config.yml'\n"],
  ['Python IndexError', 'Traceback (most recent call last):\n  File "a.py", line 4, in <module>\nIndexError: list index out of range\n'],
  ['Python ValueError', "Traceback (most recent call last):\n  File \"a.py\", line 4, in <module>\nValueError: invalid literal for int() with base 10: 'abc'\n"],
  ['JSON parse', 'SyntaxError: Unexpected token < in JSON at position 0\n    at JSON.parse (<anonymous>)\n'],
  ['call stack', 'RangeError: Maximum call stack size exceeded\n    at f (/app/a.js:2:3)\n'],
  ['promise rejection', '[UnhandledPromiseRejection: This error originated either by throwing inside of an async function without a catch block]\n'],
  ['JS SyntaxError', "SyntaxError: Unexpected identifier 'foo'\n    at wrapSafe (node:internal/modules/cjs/loader:1281:20)\n"],
  ['Java IllegalArgument', 'Exception in thread "main" java.lang.IllegalArgumentException: bad\n\tat com.a.B.c(B.java:1)\n'],
  ['Java IllegalState', 'java.lang.IllegalStateException: closed\n\tat com.a.B.c(B.java:1)\n'],
  ['Java UnsupportedOperation', 'java.lang.UnsupportedOperationException\n\tat java.base/java.util.ImmutableCollections.uoe(ImmutableCollections.java:142)\n'],
  ['Java ArrayIndexOutOfBounds', 'java.lang.ArrayIndexOutOfBoundsException: Index 5 out of bounds for length 3\n\tat com.a.B.c(B.java:1)\n'],
  ['Java ClassCast', 'java.lang.ClassCastException: class A cannot be cast to class B\n\tat com.a.B.c(B.java:1)\n'],
];

const analysisCases: { name: string; input: string; expected: unknown }[] = [];
for (const [name, text] of Object.entries(SAMPLES)) {
  analysisCases.push({ name, input: text, expected: compact(analyze(text)) });
}
for (const [name, text] of extraCases) {
  analysisCases.push({ name, input: text, expected: compact(analyze(text)) });
}
for (const input of [
  'all good, nothing to see here',
  'java.lang.NoClassDefFoundError: org/lwjgl/sdl/SDL',
  'Minecraft 1.21.1\nFabric Loader 0.16.5\norg.spongepowered.asm.mixin.transformer.throwables.MixinTransformerError: boom\n',
]) {
  analysisCases.push({ name: input.slice(0, 40), input, expected: compact(analyze(input)) });
}

const cfg = (over: Partial<AiConfig> = {}): AiConfig => ({ provider: 'anthropic', model: 'some-model', apiKey: 'key-1234567890', ...over });
const req = { system: 'SYS', user: 'USER' };

const buildRequestCases = [
  { name: 'anthropic', cfg: cfg(), req },
  { name: 'gemini', cfg: cfg({ provider: 'gemini', model: 'models/my-model' }), req },
  { name: 'openai', cfg: cfg({ provider: 'openai-compatible', baseUrl: 'https://api.openai.com/v1/' }), req },
  { name: 'local', cfg: cfg({ provider: 'openai-compatible', baseUrl: 'http://localhost:11434/v1', apiKey: '' }), req },
].map(({ name, cfg: c, req: r }) => {
  const out = buildRequest(c, r);
  return { name, cfg: clean(c), req: r, url: out.url, headers: out.init.headers, body: clean(JSON.parse(out.init.body)) };
});

const validateCases = [
  cfg({ model: '' }),
  cfg({ apiKey: '' }),
  cfg(),
  cfg({ provider: 'gemini', model: 'bad model!' }),
  cfg({ provider: 'gemini', model: 'models/good-model' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://evil.example/v1' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'https://user:pw@example.com/v1' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'https://api.openai.com/v1' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://localhost:11434/v1', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: '', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://localhost:1234/v1', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://192.168.1.20:11434/v1', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://10.0.0.5:1234/v1', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://172.16.0.9:11434/v1', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://macbook.local:11434/v1', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://192.169.1.20:11434/v1', apiKey: '' }),
  cfg({ provider: 'openai-compatible', baseUrl: 'http://8.8.8.8:11434/v1', apiKey: '' }),
].map((c) => ({ cfg: clean(c), expected: validateConfig(c) }));

const parseCases = [
  { provider: 'anthropic', json: { content: [{ type: 'text', text: 'A' }, { type: 'text', text: 'B' }] }, expected: 'AB' },
  { provider: 'gemini', json: { candidates: [{ content: { parts: [{ text: 'G' }] } }] }, expected: 'G' },
  { provider: 'openai-compatible', json: { choices: [{ message: { content: ' O ' } }] }, expected: 'O' },
  { provider: 'anthropic', json: { content: [{ type: 'image', text: 'X' }, { type: 'text', text: ' Y ' }] }, expected: 'Y' },
  { provider: 'gemini', json: { promptFeedback: { blockReason: 'SAFETY' } }, expected: '' },
  { provider: 'openai-compatible', json: { choices: [] }, expected: '' },
];

const splitCases = [
  { raw: ' thinkingcompare frames\ncheck java</think>\nThe cause is X.', thinking: 'compare frames\ncheck java', answer: 'The cause is X.' },
  { raw: 'Plain answer.', thinking: '', answer: 'Plain answer.' },
  { raw: 'before <think>why</think> after', thinking: 'why', answer: 'before  after' },
  { raw: 'lead  thinkingstill thinking', thinking: 'still thinking', answer: 'lead' },
].map((c) => ({ raw: c.raw, ...clean(splitThinking(c.raw)) }));

const redactCases = [
  'C:\\Users\\Boris\\AppData bob@example.com 192.168.1.20 Java 21.0.5 net.minecraft.client.Minecraft.<init>(Minecraft.java:512)',
  '/Users/boris/Library/x',
  '/home/boris/.minecraft',
  'k=sk-abcdefghijklmnopqrstuvwx g=AIzaSyA1234567890abcdefghijk h=ghp_abcdefghijklmnopqrstuvwxyz0123456789 Authorization: Bearer abcdefghijklmnop12345 password=hunter2 jwt=eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3.abc_def-123',
  'version 1.2.3.4 999.1.1.1 10.0.0.1',
].map((input) => {
  const r = redact(input);
  return { input, text: r.text, counts: r.counts };
});

const payloadAnalysis = analyze(Array.from({ length: 3000 }, (_, i) => (i === 1500
  ? 'java.lang.IllegalStateException: cannot open C:\\Users\\Boris\\save.dat for bob@example.com'
  : i === 1501 ? '\tat com.example.App.run(App.java:42)' : `FILLER-LINE-${i}`)).join('\n'));
const payloadCases = payloadAnalysis ? (() => {
  const p = buildPayload(payloadAnalysis);
  return [{ system: p.system, user: p.user, redactions: p.redactions }];
})() : [];

const describeCases = [
  { counts: {}, expected: describeRedactions({}) },
  { counts: { emails: 1 }, expected: describeRedactions({ emails: 1 }) },
  { counts: { emails: 1, secrets: 2 }, expected: describeRedactions({ secrets: 2, emails: 1 }) },
];

const frameLines = [
  '\tat com.example.Foo.bar(Foo.java:42)',
  '  File "app.py", line 3, in <module>',
  '    at renderList (/app/src/list.js:42:17)',
  '    at Object.openSync (node:fs:573:18)',
  'not a frame',
];
const reduceBig = Array.from({ length: 20000 }, (_, i) => `[INFO] line ${i}`);
reduceBig[10000] = 'java.lang.OutOfMemoryError: Java heap space';
const [reduceOut, reduceNote] = reduceLog(reduceBig.join('\n'));

const fixtures = {
  analysis: analysisCases,
  normalize: [
    { input: 'a\r\nb\rc\u001b[31md\u001b[0m', expected: normalizeLog('a\r\nb\rc\u001b[31md\u001b[0m') },
  ],
  frames: [{ lines: frameLines, expected: clean(parseFrames(frameLines)) }],
  confidence: [
    { flags: { exc: false, pat: false, env: false, frames: false, dep: false, corr: false }, expected: clean(score({ exc: false, pat: false, env: false, frames: false, dep: false, corr: false })) },
    { flags: { exc: true, pat: true, env: false, frames: false, dep: false, corr: false }, expected: clean(score({ exc: true, pat: true, env: false, frames: false, dep: false, corr: false })) },
    { flags: { exc: true, pat: true, env: true, frames: true, dep: true, corr: true }, expected: clean(score({ exc: true, pat: true, env: true, frames: true, dep: true, corr: true })) },
  ],
  reduce: [{ inputLength: reduceBig.join('\n').length, out: reduceOut, note: reduceNote }],
  systemPrompt: SYSTEM_PROMPT,
  baseUrlPresets: BASE_URL_PRESETS,
  payload: payloadCases,
  redact: redactCases,
  describe: describeCases,
  validate: validateCases,
  buildRequest: buildRequestCases,
  parseResponse: parseCases,
  splitThinking: splitCases,
};

const dir = 'ios/Tests/CrashLensTests';
mkdirSync(dir, { recursive: true });
writeFileSync(`${dir}/parity-fixtures.json`, `${JSON.stringify(fixtures, null, 1)}\n`);
console.log(`Wrote ${dir}/parity-fixtures.json (${analysisCases.length} analysis cases)`);
