// Pi 1.10.0 的 Bun 入口约定：将 QuickJS WASM 的虚拟文件路径交给沙箱。
import wasm from 'quickjs-wasi/quickjs.wasm';
import { setEmbeddedQuickJSWasmPath } from './node_modules/@earendil-works/pi-coding-agent/dist/config.js';

setEmbeddedQuickJSWasmPath(wasm);
await import('./src/standalone.ts');
