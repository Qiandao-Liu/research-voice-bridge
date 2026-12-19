// Explicit opt-in: uses one subscription turn in a temporary directory.
const fs = require("node:fs"),
  os = require("node:os"),
  assert = require("node:assert/strict");
const cwd = fs.mkdtempSync(os.tmpdir() + "/voice-smoke-");
const state = new Map(),
  commands = {},
  subs = [],
  lines = [];
let error;
const fake = {
  workspace: {
    workspaceFolders: [{ uri: { fsPath: cwd } }],
    isTrusted: true,
    onDidChangeConfiguration() {},
    getConfiguration: () => ({ get: () => undefined }),
  },
  env: {},
  extensions: { getExtension: () => undefined },
  StatusBarAlignment: {},
  window: {
    createOutputChannel: () => ({
      appendLine: (s) => {
        console.log(s);
        lines.push(s);
      },
    }),
    createStatusBarItem: () => ({ show() {} }),
    showErrorMessage: (e) => {
      error = e;
      console.error(e);
    },
    showInputBox: () => "Reply only VOICE_OK. Do not call any tools.",
  },
  commands: { registerCommand: (k, f) => (commands[k.split(".")[1]] = f) },
};
const Module = require("node:module"),
  orig = Module._load;
Module._load = function (k, ...a) {
  return k === "vscode" ? fake : orig.call(this, k, ...a);
};
function init() {
  require("../src/extension").activate({
    subscriptions: subs,
    workspaceState: {
      get: (k) => state.get(k),
      update: (k, v) => state.set(k, v),
    },
  });
}
function close() {
  subs.splice(0).forEach((s) => s?.dispose?.());
}
async function main() {
  init();
  await commands.ask();
  for (let i = 0; i < 180 && !error && !lines.includes("completed "); i++)
    await new Promise((r) => setTimeout(r, 500));
  assert(!error);
  assert(lines.includes("completed "));
  assert(lines.some((l) => l.includes("Codex › VOICE_OK")));
  close();
  lines.length = 0;
  init();
  fake.window.showQuickPick = (items) =>
    items.find((i) => i.description === state.get("thread"));
  await commands.resume();
  assert(lines.some((l) => l.includes("Codex › VOICE_OK")));
}
main().finally(close);
