/**
 * On-device AI: runs a small language model inside the WebView with WebLLM (WebGPU).
 * The model weights are downloaded once and kept in the device cache, after that the
 * second opinion works with no network at all. Nothing leaves the device.
 */
import type { AiRequest } from './providers.js';

export const ON_DEVICE_LABEL = 'On-device model (offline, no key)';

export interface OnDeviceModel { id: string; label: string; size: string; note: string }

/** Models that are known to exist in the bundled WebLLM build and fit on a phone or tablet. */
export const ON_DEVICE_MODELS: OnDeviceModel[] = [
  { id: 'SmolLM2-360M-Instruct-q4f16_1-MLC', label: 'SmolLM2 360M', size: '~250 MB', note: 'Fastest and smallest. Good for short answers.' },
  { id: 'Qwen2.5-1.5B-Instruct-q4f16_1-MLC', label: 'Qwen2.5 1.5B Coder (recommended)', size: '~1.2 GB', note: 'Balanced quality and speed on modern iPhones.' },
  { id: 'DeepSeek-R1-Distill-Qwen-1.5B-q4f16_1-MLC', label: 'DeepSeek R1 Distill 1.5B (thinking)', size: '~1.2 GB', note: 'Shows its reasoning steps before the answer.' },
  { id: 'Llama-3.2-3B-Instruct-q4f16_1-MLC', label: 'Llama 3.2 3B', size: '~2.3 GB', note: 'Better answers, needs more memory and free storage.' },
  { id: 'Qwen2.5-Coder-3B-Instruct-q4f16_1-MLC', label: 'Qwen2.5 Coder 3B', size: '~2.1 GB', note: 'Tuned for code and technical errors.' },
];
export const DEFAULT_ON_DEVICE_MODEL = 'Qwen2.5-1.5B-Instruct-q4f16_1-MLC';

export interface OnDeviceProgress { progress: number; text: string }
export type ChatRole = 'system' | 'user' | 'assistant';
export interface OnDeviceEngine {
  chat: { completions: { create(o: {
    messages: { role: ChatRole; content: string }[];
    temperature?: number; max_tokens?: number; stream?: boolean;
  }): Promise<{ choices: { message: { content?: string | null } }[] }> } };
}
export type OnDeviceLoader = (model: string, onProgress?: (p: OnDeviceProgress) => void) => Promise<OnDeviceEngine>;

/** Tells whether this browser or WebView can run an on-device model (WebGPU is required). */
export function onDeviceSupport(): { ok: boolean; reason?: string } {
  const gpu = typeof navigator !== 'undefined' ? (navigator as Navigator & { gpu?: unknown }).gpu : undefined;
  if (!gpu) return { ok: false, reason: 'This device or browser does not offer WebGPU, so on-device models cannot run here. Use a local Ollama/LM Studio server or a cloud provider instead.' };
  return { ok: true };
}

/** Maps the CrashLens request to OpenAI-style chat messages, keeping the untrusted-data warning intact. */
export function toChatMessages(req: AiRequest): { role: ChatRole; content: string }[] {
  return [
    { role: 'system', content: req.system },
    { role: 'user', content: req.user },
  ];
}

/** Splits a reasoning model's output into its thinking part and the final answer. */
export function splitThinking(raw: string): { thinking: string; answer: string } {
  let text = (raw ?? '').trim();
  const think: string[] = [];
  text = text.replace(/<think>([\s\S]*?)<\/think>/gi, (_m, inner: string) => { think.push(inner.trim()); return ''; }).trim();
  const open = text.search(/<think>/i);
  if (open !== -1) { think.unshift(text.slice(open + 7).trim()); text = text.slice(0, open).trim(); }
  text = text.replace(/<\/?think>/gi, '').trim();
  return { thinking: think.filter(Boolean).join('\n\n'), answer: text };
}

const cache = new Map<string, Promise<OnDeviceEngine>>();

/** Default loader: imports WebLLM lazily so the app stays small until the user asks for an on-device answer. */
const webllmLoader: OnDeviceLoader = async (model, onProgress) => {
  const webllm = await import('@mlc-ai/web-llm');
  const engine = await webllm.CreateMLCEngine(model, {
    initProgressCallback: (r: { progress?: number; text?: string }) => onProgress?.({ progress: typeof r.progress === 'number' ? r.progress : 0, text: r.text || '' }),
  });
  return engine as unknown as OnDeviceEngine;
};

/** Loads the model once and reuses it for the session. The weights stay cached on the device for offline use. */
export function loadOnDeviceModel(model: string, onProgress?: (p: OnDeviceProgress) => void, loader: OnDeviceLoader = webllmLoader): Promise<OnDeviceEngine> {
  const key = model.trim();
  let p = cache.get(key);
  if (!p) {
    p = loader(key, onProgress).catch((err: unknown) => { cache.delete(key); throw err; });
    cache.set(key, p);
  }
  return p;
}

export function clearOnDeviceCache(): void { cache.clear(); }

export async function askOnDevice(engine: OnDeviceEngine, req: AiRequest): Promise<string> {
  let res: Awaited<ReturnType<OnDeviceEngine['chat']['completions']['create']>>;
  try {
    res = await engine.chat.completions.create({ messages: toChatMessages(req), temperature: 0.2, max_tokens: 900, stream: false });
  } catch (e) {
    throw new Error(`The on-device model failed: ${e instanceof Error ? e.message : String(e)}`);
  }
  const content = res.choices[0]?.message?.content;
  const answer = splitThinking(content ?? '').answer;
  if (!answer) throw new Error('The on-device model returned an empty answer. Try again, or pick a different model.');
  return answer;
}
