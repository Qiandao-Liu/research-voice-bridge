const test = require("node:test"),
  assert = require("node:assert/strict");
const core = require("./core");
test("sentence before completion, split fences, logs, JSON, paths", () => {
  const out = [],
    s = new core.Stream((x) => out.push(x));
  s.push("模型有效。Next");
  assert.deepEqual(out, ["模型有效。"]);
  s.push(" test.\n``");
  s.push(
    '`py\nprint("bad。")\n```\n{"raw":true}\nINFO debug.\n/Users/me/out.csv\n结束',
    true,
  );
  assert.deepEqual(out, ["模型有效。", "Next test.", "结束"]);
});
test("commands require entire utterance", () => {
  assert.equal(core.command("停止播报。"), "stop");
  assert.equal(core.command("Cancel task!"), "cancel");
  assert.equal(core.command("Please explain cancel task"), undefined);
  assert.equal(core.command("切换到更高的 reasoning effort。"), "higher");
});
test("least privilege", () => {
  for (const w of [false, true]) {
    const p = core.policy("/tmp", "dynamic", w);
    assert.equal(p.sandbox, w ? "workspace-write" : "read-only");
    assert.equal(p.approvalPolicy, "untrusted");
    assert.equal(p.approvalsReviewer, "user");
  }
});
test("headphone actions are opt-in, mode-specific and local only", () => {
  const action = core.gestureAction;
  assert.equal(action("off", "next"), undefined);
  assert.equal(action("presses", "tiltLeft"), undefined);
  assert.equal(action("tilts", "previous"), undefined);
  assert.equal(action("presses", "next"), "mute");
  assert.equal(action("presses", "previous"), "repeat");
  assert.equal(action("tilts", "tiltLeft"), "repeat");
  assert.equal(action("tilts", "tiltRight"), "status");
  assert.equal(action("both", "tiltLeft", { tiltLeft: "mute" }), "mute");
  assert.equal(action("both", "next", { next: "none" }), undefined);
  assert.equal(action("both", "next", { next: "cancel" }), undefined);
  assert.equal(action("both", "approve", { approve: "status" }), undefined);
});

test(
  "native head tilts and speech buffering at 16 and 48 kHz",
  { skip: process.platform !== "darwin" },
  () => {
    const fs = require("node:fs"),
      path = require("node:path"),
      { execFileSync } = require("node:child_process");
    const tmp = fs.mkdtempSync(
      path.join(require("node:os").tmpdir(), "bridge-motion-"),
    );
    const bin = path.join(tmp, "test-tilts");
    try {
      execFileSync(
        "swiftc",
        [
          "native/TiltDetector.swift",
          "native/SpeechBuffer.swift",
          "native/tests/main.swift",
          "-o",
          bin,
        ],
        { cwd: __dirname },
      );
      execFileSync(bin);
    } finally {
      fs.rmSync(tmp, { recursive: true, force: true });
    }
  },
);

test("simulated 10 rounds, interruption, queue, approvals, recovery", async () => {
  const commands = {},
    calls = [],
    spoken = [],
    responses = [],
    state = new Map(),
    subs = [];
  let event, hear, changeSettings;
  const settings = {
    recognizer: "mixed",
    manual: false,
    terms: "Codex",
    airPodsControls: "off",
  };
  const bar = { show() {} };
  const tick = () => new Promise((r) => setImmediate(r));
  class Fake {
    constructor(b, c, on) {
      event = (method, params = {}, id) =>
        on({ id, method, params: { threadId: "t", ...params } });
    }
    async setup() {
      return [
        {
          model: "dynamic",
          supportedReasoningEfforts: [
            { reasoningEffort: "high" },
            { reasoningEffort: "xhigh" },
          ],
          defaultReasoningEffort: "high",
        },
      ];
    }
    send(m) {
      responses.push(m);
    }
    call(method, p) {
      calls.push({ method, p });
      if (method === "thread/start")
        return {
          ...p,
          thread: { id: "t", cwd: p.cwd, turns: [] },
          sandbox: { type: "readOnly" },
        };
      return { turn: { id: "running" } };
    }
    kill() {}
  }
  const vscode = {
    workspace: {
      workspaceFolders: [{ uri: { fsPath: process.cwd() } }],
      isTrusted: true,
      onDidChangeConfiguration(cb) {
        changeSettings = cb;
      },
      getConfiguration: () => ({
        get: (k) => settings[k],
        update: (k, value) => {
          settings[k] = value;
          changeSettings({
            affectsConfiguration: (name) => name === "researchVoice." + k,
          });
        },
      }),
    },
    env: {},
    extensions: { getExtension() {} },
    StatusBarAlignment: {},
    ConfigurationTarget: { Global: 1 },
    window: {
      createOutputChannel: () => ({ appendLine() {} }),
      createStatusBarItem: () => bar,
      showQuickPick: (items) => items.find((x) => x.mode === "both"),
      showWarningMessage: () => "Decline",
      showErrorMessage: assert.fail,
    },
    commands: { registerCommand: (k, f) => (commands[k.split(".")[1]] = f) },
  };
  const mod = require("module"),
    orig = mod._load;
  mod._load = function (k, ...a) {
    if (k === "vscode") return vscode;
    if (k === "./core")
      return {
        ...core,
        Server: Fake,
        pipe: (b, args, c, on) => {
          hear = on;
          return { send: (m) => spoken.push(m), kill() {} };
        },
      };
    return orig.call(this, k, ...a);
  };
  const ext = require("./extension");
  mod._load = orig;
  ext.activate({
    asAbsolutePath: (x) => x,
    subscriptions: subs,
    workspaceState: {
      get: (k, d) => state.get(k) ?? d,
      update: (k, v) => state.set(k, v),
    },
  });
  await commands.toggle();
  assert.equal(spoken[0].modelDirectory, "offline");
  const done = () => event("turn/completed", { turn: { status: "completed" } });
  for (let n = 0; n < 10; n++) {
    hear({ text: "讨论 hypothesis " + n });
    await tick();
    event("item/agentMessage/delta", { itemId: "i", delta: "有证据。" });
    assert.equal(spoken.at(-1).text, "有证据。");
    event("item/completed", {
      item: { type: "agentMessage", id: "i", text: "有证据。" },
    });
    done();
    await tick();
  }
  assert.equal(calls.filter((x) => x.method === "turn/start").length, 10);
  assert.equal(spoken[0].airPodsControls, "off");
  const before = spoken.length;
  hear({ gesture: "previous" });
  assert.equal(spoken.length, before);
  await commands.airPods();
  assert.deepEqual(spoken.at(-1), { op: "controls", mode: "both" });
  hear({ speaking: "paused" });
  assert.match(bar.text, /Speech paused/);
  hear({ speaking: "yes" });
  assert.match(bar.text, /Speaking/);
  const requestCount = calls.length;
  hear({ gesture: "previous" });
  assert.equal(spoken.at(-1).text, "有证据。");
  hear({ gesture: "tiltRight" });
  assert.equal(spoken.at(-1).text, "No task is running.");
  assert.equal(calls.length, requestCount);
  hear({ text: "increase reasoning effort" });
  await tick();
  hear({ text: "test" });
  await tick();
  assert.equal(calls.at(-1).p.effort, "xhigh");
  hear({ gesture: "next" });
  assert.deepEqual(spoken.at(-1), { op: "stop" });
  event("item/agentMessage/delta", { itemId: "quiet", delta: "静音。" });
  assert.deepEqual(spoken.at(-1), { op: "stop" });
  hear({ barge: "yes" });
  hear({ text: "停止播报" });
  await tick();
  assert.equal(spoken.at(-1).op, "stop");
  assert(!calls.some((x) => x.method === "turn/interrupt"));
  event("item/commandExecution/requestApproval", {}, 42);
  hear({ gesture: "tiltRight" });
  assert.equal(spoken.at(-1).text, "Waiting for approval in VS Code.");
  assert.equal(responses.length, 0);
  await commands.review();
  assert.equal(responses[0].result.decision, "decline");
  hear({ text: "next" });
  await tick();
  assert.equal(calls.at(-1).p.input[0].text, "test");
  done();
  await tick();
  assert.equal(calls.at(-1).p.input[0].text, "next");
  hear({ text: "取消当前任务" });
  await tick();
  assert.equal(calls.at(-1).method, "turn/interrupt");
  done();
  await commands.toggle();
  const end = spoken.length;
  hear({ gesture: "previous" });
  assert.equal(spoken.length, end);
  // The shortcut works from idle with default settings, without persisting a mode change.
  const startIndex = spoken.length;
  await commands.hold();
  assert.equal(spoken[startIndex].op, "start");
  assert.equal(spoken[startIndex].manual, true);
  assert.deepEqual(spoken.at(-1), { op: "hold" });
  await commands.hold();
  assert.equal(spoken.length, startIndex + 3);
  assert.deepEqual(spoken.at(-1), { op: "hold" });
  assert.equal(settings.manual, false);
  await commands.stop();
  settings.recognizer = "apple";
  await commands.start();
  assert.equal(spoken.at(-1).modelDirectory, undefined);
  assert.equal(spoken.at(-1).manual, false);
  const activeIndex = spoken.length;
  await commands.hold();
  assert.deepEqual(spoken.slice(activeIndex), [{ op: "hold" }]);
  await commands.hold();
  assert.equal(settings.manual, false);
  await commands.stop();
  const opened = [];
  vscode.window.showQuickPick = (items) => items.find((x) => x.fresh === false);
  vscode.window.showOpenDialog = () => [{ fsPath: "/example" }];
  vscode.commands.executeCommand = (...args) => opened.push(args);
  await commands.workspace();
  assert.deepEqual(opened, [
    ["vscode.openFolder", { fsPath: "/example" }, true],
  ]);
});

test("both READMEs cover the extension settings, commands and voice controls", () => {
  const { readFileSync } = require("node:fs");
  const { commands, configuration } = require("./package.json").contributes;
  const names = [
    ...commands.map(({ title }) => title.replace(/^Voice Bridge: /, "")),
    ...Object.keys(configuration.properties),
  ];
  for (const file of ["README.md", "README.zh-CN.md"]) {
    const doc = readFileSync(
      require("node:path").join(__dirname, file),
      "utf8",
    );
    for (const name of names) {
      assert.ok(doc.includes("`" + name + "`"), file + " is missing " + name);
    }

    const bilingual = file === "README.zh-CN.md";
    const table = doc
      .split("\n\n")
      .find((part) => part.startsWith("| English |"));
    assert.ok(table, file + " is missing its voice controls table");
    const actions = new Set();
    for (const row of table.split("\n").slice(2)) {
      const [, english, chinese] = row.split("|");
      const action = core.command(english);
      assert.ok(action, file + " has an unknown phrase " + english);
      if (bilingual)
        assert.equal(
          core.command(chinese),
          action,
          file + " mismatched " + row,
        );
      actions.add(action);
    }
    assert.deepEqual(
      actions,
      new Set([
        "stop",
        "resume",
        "repeat",
        "status",
        "cancel",
        "higher",
        "note",
        "end",
      ]),
    );
  }
});

test("Interface strings and English documentation stay in English", () => {
  for (const file of [
    "extension.js",
    "package.json",
    "launcher/main.swift",
    "native/main.swift",
    "native/HeadphoneControls.swift",
    "README.md",
    "ARCHITECTURE.md",
    "CHECKLIST.md",
  ]) {
    assert.doesNotMatch(
      require("node:fs").readFileSync(file, "utf8"),
      /\p{Script=Han}/u,
      file,
    );
  }
});
