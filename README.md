# CrashLens

**Turn scary errors into understandable answers.**

[![CI](https://github.com/brogamery2-byte/crashlens/actions/workflows/ci.yml/badge.svg)](https://github.com/brogamery2-byte/crashlens/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/brogamery2-byte/crashlens)](https://github.com/brogamery2-byte/crashlens/releases)
[![License: MIT](https://img.shields.io/github/license/brogamery2-byte/crashlens)](LICENSE)
[![Last commit](https://img.shields.io/github/last-commit/brogamery2-byte/crashlens)](https://github.com/brogamery2-byte/crashlens/commits/main)
[![Live production](https://img.shields.io/badge/production-crashlens.pages.dev-blue)](https://crashlens.pages.dev)
[![Live preview](https://img.shields.io/badge/preview-beta.crashlens.pages.dev-orange)](https://beta.crashlens.pages.dev)
[![Runs locally](https://img.shields.io/badge/privacy-runs%20locally-brightgreen)](#privacy)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen)](#contributing)
[![Project On Hold](https://img.shields.io/badge/Project-On%20Hold-yellow)](#contributing)

CrashLens is an open-source developer tool that takes error messages, stack traces and crash logs and explains what happened, why, and what to try. Analysis is deterministic (parsers and pattern matching) and runs entirely in your browser or app.

The `version/2.0-alpha` branch adds a native iOS app (SwiftUI with Liquid Glass, made for sideloading with SideStore), more error patterns (including Swift/iOS crashes), and AI second opinions that work offline with Apple's on-device model, a small downloadable local language model (llama.cpp) on every device, a built-in offline model, or local Ollama/LM Studio/llama.cpp servers.

> Status: early version. The UI is a single static page (`index.html`); the analysis engine also exists as tested TypeScript modules in `src/`.

<!-- Screenshots: add images to /docs and link them here -->

## Try it

**[crashlens.pages.dev](https://crashlens.pages.dev)**: paste an error or log, or pick one of the built-in examples. Everything runs in your browser; nothing is uploaded.

## Features

- Paste, upload (text files up to 25 MB) or drag and drop a log. The whole file is scanned in a background Web Worker, and a virtualized viewer keeps huge logs smooth
- Stack trace parsing for Java, Python and JavaScript
- Language and platform classification, including Minecraft detection
- Minecraft details: Minecraft/loader/Java versions, OS, mod list (Fabric crash report format), suspected mod
- 65 built-in error patterns with causes, fixes (difficulty, risk, copy-only commands) and official docs links where known, including Swift/iOS crashes
- Transparent confidence score with the evidence behind it
- Evidence view with "Show in original log", plus a searchable log viewer
- Local history (summaries by default; full logs only if you opt in), settings, light/dark theme
- Optional AI second opinion that can run fully offline: Apple's built-in on-device model (iOS 26+), a small local llama.cpp model downloaded in the app (SmolLM2 360M or Qwen2.5 0.5B, about 271–398 MB), a built-in offline answer writer, or a local OpenAI-compatible server (Ollama, LM Studio, llama.cpp); the web version also offers a WebGPU model (WebLLM)
- Native iOS app (SwiftUI + Liquid Glass) for sideloading with SideStore

## Supported errors

Java (NoClassDefFoundError, ClassNotFoundException, NullPointerException, OutOfMemoryError, StackOverflowError, UnsupportedClassVersionError, IllegalArgument/IllegalState/UnsupportedOperation/ClassCast/ArrayIndexOutOfBounds), Python (ModuleNotFoundError, ImportError, KeyError, IndexError, AttributeError, FileNotFoundError, ValueError, TypeError), JavaScript/Node.js (TypeError, ReferenceError, SyntaxError, invalid JSON, call stack overflow, unhandled rejections, module resolution, ESM/CommonJS conflicts, npm ERESOLVE and EACCES), TypeScript compiler errors, Node.js (ENOENT, EADDRINUSE, ECONNREFUSED, CORS blocks, failed fetch, X is not a function), Python (ZeroDivisionError, PermissionError, MemoryError, RecursionError, JSONDecodeError, ConnectionError/TimeoutError), Java (NumberFormatException, ConcurrentModificationException, DateTimeParseException), Git (push rejected, authentication, merge conflicts, detached HEAD, not a repository, branch without upstream), Swift/iOS (uncaught exceptions, Swift fatal errors, EXC_BAD_ACCESS, EXC_BREAKPOINT, SIGABRT), C/C++ (undefined reference, missing headers, undeclared identifiers, segfault), Minecraft (LWJGL, Mixin, dependencies, Java version, Forge/NeoForge loading, OpenGL/GLFW, Paper/Spigot plugins). Other exceptions get a generic explanation. See the in-app "Supported formats" page for limits.

## Run it

```
npm install
npm run dev       # local dev server
npm run build     # production build into dist/
npm run preview   # serve the production build
```

The UI uses ES modules, so opening `index.html` directly from disk no longer works; use the dev server or a build.

**Hosting (Cloudflare Pages, Netlify, GitHub Pages):** build command `npm run build`, output directory `dist`. If the host's default Node version is old, set `NODE_VERSION=22`.

## iOS app (SideStore)

The iOS app is a native SwiftUI app (no WebView, no Capacitor). It is in `ios/` and uses the bundle ID `dev.crashlens.app`. It has the same analyzer and error patterns, a Liquid Glass interface on iOS 26 (and frosted glass cards on iOS 17–18), and offline AI. The on-device AI uses Apple's Foundation Models model when Apple Intelligence is available. On other devices you can download a small real language model that runs locally with llama.cpp. Without a downloaded model it uses CrashLens's built-in offline model, which needs no download and no Apple Intelligence.

**Build an unsigned IPA with GitHub Actions (no Mac needed).** Push to a `version/**` branch or run the **iOS unsigned IPA** workflow by hand. It builds on a macOS 26 runner with Xcode 26 and uploads `CrashLens-unsigned.ipa` as an artifact. SideStore signs the app on the device with your own Apple ID, so no certificates or Apple Developer account are needed here.

**Install with SideStore:**

1. Download `CrashLens-unsigned.ipa` from the workflow run.
2. Open SideStore, tap the plus button, and pick the IPA.
3. SideStore signs and installs it. The first install also installs SideStore's VPN helper for refreshes.

**Build on a Mac (Xcode 26 or newer):**

```
open ios/App/App.xcodeproj
```

The analyzer, patterns and AI code live in `ios/App/App/*.swift`. `ios/App/App/Patterns.swift` is generated from `src/analyzer/patterns.ts`; keep both in sync when you add a rule.

On a Mac you can also make an unsigned IPA for SideStore without Xcode's UI:

```
xcodebuild -project ios/App/App.xcodeproj -scheme App -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build
mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/App.app Payload/App.app
zip -qry CrashLens-unsigned.ipa Payload
```

Notes: the iOS deployment target is iOS 17.0 (required by the bundled llama.cpp runtime for local models). The app uses the local network only to reach a local model server on your network; iOS asks for local network permission the first time you use one. Plain http is allowed only for localhost and private network addresses. On a phone `localhost` means the phone itself, so enter your computer's local IP address (for example `http://192.168.1.20:11434/v1`).

## Offline AI models

AI second opinion is still off by default. In Settings you can choose:

- **On-device model (offline, no key):** in the iOS app, runs Apple's built-in model (Foundation Models, iOS 26 or later with Apple Intelligence) when it is available. On other phones and tablets, open Settings and download a small real language model: SmolLM2 360M Instruct (about 271 MB) or Qwen2.5 0.5B Instruct (about 398 MB). Both are Apache 2.0 models in GGUF format and run on the phone with llama.cpp (Metal on iPhone), with no key, no network and no Apple Intelligence after the one-time download. The download is checked with SHA-256. You can also import your own GGUF file from Files. Without a downloaded model (or if the model fails), it uses CrashLens's built-in offline model, which turns the rule-based findings into a short answer with no download. That fallback is not a neural language model. In the web version, runs a small model in the browser with WebGPU (WebLLM); the weights are downloaded once and kept on the device.
- **OpenAI-compatible local server:** Ollama, LM Studio or llama.cpp on the same device or on your local network. Pick a preset, enter the base URL, and leave the key empty. For Ollama, allow the app origin with `OLLAMA_ORIGINS` if it blocks browser requests.
- **Cloud providers:** Anthropic, Google Gemini, or a hosted OpenAI-compatible API with your own key.

All choices keep the same safety rule: nothing is sent or generated until you review the preview excerpt.

## Development

```
npm run typecheck   # tsc --noEmit
npm test            # vitest
```

Swift tests for the iOS analyzer and AI helpers use fixtures generated from the TypeScript code. The iOS workflow runs them before it builds the app:

```
npx esbuild scripts/gen-swift-fixtures.ts --bundle --platform=node --format=esm --outfile=/tmp/gen-swift-fixtures.mjs && node /tmp/gen-swift-fixtures.mjs
swift test --package-path ios   # macOS only
```

## Project structure

```
index.html            page skeleton
vite.config.js        Vite config
src/ui/main.js        UI (plain JavaScript; renders results from the analyzer)
src/ui/analysis.worker.js  runs the analyzer in a Web Worker
src/ui/style.css      styles
src/analyzer/         the engine as TypeScript modules (the only copy)
  stacktrace.ts       exception-line regex and Java/Python/JS frame parser
  classifier.ts       language detection
  environment.ts      Minecraft/loader/Java/OS detection, suspected mod
  patterns.ts         pattern database
  confidence.ts       evidence-weighted score
  analyze.ts          the pipeline
  normalize.ts        line normalization and log reduction
  index.ts            public API and RuleBasedAnalyzer (AnalysisProvider)
src/ai/                optional AI second opinion
  redact.ts           masks emails, user folders, IPs, key-shaped strings
  prompt.ts           builds the excerpt that would be sent (never the full log)
  providers.ts        Anthropic, Google Gemini and OpenAI-compatible adapters, local server URL rules
  ondevice.ts         offline on-device model (WebLLM/WebGPU), lazy loaded
ios/                  native SwiftUI Xcode project, iOS 17+ (Liquid Glass on iOS 26); local models use llama.cpp
src/samples.ts        example inputs
tests/                Vitest tests for the engine
```

The UI and tests share the same engine code. The UI layer itself has no automated tests yet.

## Privacy

Logs are processed locally. Nothing is uploaded. Uploaded files are read as text and never executed, and log content is rendered as plain text. Commands in suggested fixes are only displayed for you to copy.

**Optional AI second opinion (off by default).** In Settings you can turn on an "Ask AI" button and choose an on-device offline model, a local OpenAI-compatible server (Ollama, LM Studio, llama.cpp), or a cloud provider with your own key (Anthropic, Google Gemini, OpenAI, OpenRouter, Groq). Nothing is sent or generated until you press Send on a preview that shows the exact text:

- Only a short summary, a few evidence lines and the top stack frames are included. The full log is never sent.
- Emails, user folder names, IP addresses and key-shaped strings are masked first. This is best effort, which is why you review the preview.
- Requests go directly from your browser or app to the provider or local model server. CrashLens has no server and never sees your key. With an on-device model, the excerpt is not sent anywhere.
- The on-device model weights are downloaded once from the model host and kept on the device; later runs are offline.
- The key stays in memory and disappears when you close the tab, unless you tick "Remember the key on this device" (stored unencrypted in the browser).
- The answer is shown as plain text, labeled as AI-generated, and nothing in it is ever executed.
- Some providers may block direct browser requests (CORS). Use "Test connection" in Settings to check.

## Confidence

A fixed-weight sum of evidence: exception found +25, specific pattern +25, known environment +15, stack frame +15, dependency relationship +10, two or more matching lines +10.

## Roadmap

- [x] Basic log analysis
- [x] Stack trace parsing (Java, Python, JavaScript)
- [x] Error classification
- [x] Minecraft detection
- [x] Local history
- [x] Responsive UI
- [x] Analyzer split into TypeScript modules with Vitest tests and CI (typecheck, test, build)
- [x] UI wired to the TypeScript modules (Vite)
- [ ] Convert the UI script to TypeScript, add UI tests, ESLint and Prettier
- [x] Native iOS app (SwiftUI + Liquid Glass) with unsigned IPA workflow for SideStore
- [x] Offline AI: on-device WebLLM model and local Ollama/LM Studio/llama.cpp support
- [ ] More patterns (merge conflicts, ESM/CommonJS, compiler errors)
- [x] Web Worker parsing and a virtualized viewer for very large logs
- [x] Optional AI second opinion with your own API key (off by default)
- [ ] CLI, GitHub Action, VS Code extension

## Contributing

Issues and pull requests are welcome. New patterns are the easiest contribution: add an entry to `src/analyzer/patterns.ts` and a test case in `tests/analyzer.test.ts`.

## License

MIT, see [LICENSE](LICENSE).
