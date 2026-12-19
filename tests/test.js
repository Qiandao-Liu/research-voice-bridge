const test = require("node:test"),
  assert = require("node:assert/strict");
const core = require("../src/core");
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
  assert.equal(core.command("确认发送。"), "send");
  assert.equal(core.command("Send draft!"), "send");
  assert.equal(core.command("Please send draft"), undefined);
  assert.equal(core.command("等我说确认发送"), undefined);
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
test("headphone actions are opt-in, mode-specific and restricted by input source", () => {
  const action = core.gestureAction;
  assert.equal(action("off", "next"), undefined);
  assert.equal(action("presses", "tiltLeft"), undefined);
  assert.equal(action("tilts", "previous"), undefined);
  assert.equal(action("presses", "next"), "mute");
  assert.equal(action("presses", "previous"), "repeat");
  assert.equal(action("tilts", "tiltLeft"), "togglePlayback");
  assert.equal(action("tilts", "tiltRight"), "confirmSend");
  assert.equal(action("both", "tiltLeft", { tiltLeft: "mute" }), "mute");
  assert.equal(action("both", "next", { next: "confirmSend" }), undefined);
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
          "src/native/TiltDetector.swift",
          "src/native/SpeechBuffer.swift",
          "src/native/tests/main.swift",
          "-o",
          bin,
        ],
        { cwd: require("node:path").dirname(__dirname) },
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
  const ext = require("../src/extension");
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
  assert.equal(spoken[0].manual, false);
  const done = () => event("turn/completed", { turn: { status: "completed" } });
  for (let n = 0; n < 10; n++) {
    hear({ text: "讨论 hypothesis " + n });
    await tick();
    assert.equal(calls.filter((x) => x.method === "turn/start").length, n);
    assert.match(bar.text, /Draft ready/);
    hear({ text: "after a long pause" });
    await tick();
    assert.equal(calls.filter((x) => x.method === "turn/start").length, n);
    hear({ text: n % 2 ? "确认发送。" : "Send draft." });
    await tick();
    assert.equal(
      calls.at(-1).p.input[0].text,
      "讨论 hypothesis " + n + " after a long pause",
    );
    assert.doesNotMatch(bar.text, /Draft ready/);
    event("item/agentMessage/delta", { itemId: "i", delta: "有证据。" });
    assert.equal(spoken.at(-1).text, "有证据。");
    event("item/completed", {
      item: { type: "agentMessage", id: "i", text: "有证据。" },
    });
    done();
    await tick();
  }
  assert.equal(calls.filter((x) => x.method === "turn/start").length, 10);
  assert.equal(spoken.filter((x) => x.op === "start").length, 1);
  assert.equal(spoken.filter((x) => x.op === "hold").length, 0);
  assert.equal(spoken.filter((x) => x.op === "say").length, 10);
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
  hear({ gesture: "tiltLeft" });
  assert.equal(spoken.at(-1).op, "togglePlayback");
  hear({ text: "暂停朗读" });
  await tick();
  assert.equal(spoken.at(-1).op, "pause");
  hear({ speaking: "paused" });
  hear({ text: "这段只是插话" });
  await tick();
  hear({ text: "继续朗读" });
  await tick();
  assert.equal(spoken.at(-1).op, "resume");
  assert.match(bar.text, /Draft ready/);
  hear({ text: "清空草稿" });
  await tick();
  hear({ text: "send draft" });
  await tick();
  assert.doesNotMatch(bar.text, /Draft ready/);
  hear({ text: "experiment status" });
  await tick();
  assert.equal(spoken.at(-1).text, "No task is running.");
  assert.equal(calls.length, requestCount);
  hear({ text: "increase reasoning effort" });
  await tick();
  hear({ text: "test" });
  await tick();
  hear({ gesture: "tiltRight" });
  assert.match(bar.text, /Tilt again/);
  hear({ busyGesture: "tiltRight" });
  assert.doesNotMatch(bar.text, /Tilt again/);
  hear({ gesture: "tiltRight" });
  await tick();
  assert.equal(calls.length, requestCount);
  hear({ gesture: "tiltRight" });
  await tick();
  assert.equal(calls.at(-1).p.input[0].text, "test");
  assert.equal(calls.at(-1).p.effort, "xhigh");
  hear({ gesture: "next" });
  assert.deepEqual(spoken.at(-1), { op: "stop" });
  event("item/agentMessage/delta", { itemId: "quiet", delta: "静音。" });
  assert.deepEqual(spoken.at(-1), { op: "stop" });
  hear({ text: "停止播报" });
  await tick();
  assert.equal(spoken.at(-1).op, "stop");
  assert(!calls.some((x) => x.method === "turn/interrupt"));
  event("item/commandExecution/requestApproval", {}, 42);
  hear({ text: "experiment status" });
  await tick();
  assert.equal(spoken.at(-1).text, "Waiting for approval in VS Code.");
  assert.equal(responses.length, 0);
  await commands.review();
  assert.equal(responses[0].result.decision, "decline");
  hear({ text: "next" });
  await tick();
  hear({ text: "确认发送" });
  await tick();
  assert.equal(calls.at(-1).p.input[0].text, "test");
  done();
  await tick();
  assert.equal(calls.at(-1).p.input[0].text, "next");
  hear({ text: "取消当前任务" });
  await tick();
  assert.equal(calls.at(-1).method, "turn/interrupt");
  done();
  hear({ text: "draft to forget" });
  await tick();
  await commands.toggle();
  const end = spoken.length;
  hear({ gesture: "previous" });
  assert.equal(spoken.length, end);
  const keys = require("../package.json").contributes.keybindings;
  assert.ok(
    keys.some(
      (k) =>
        k.key === "cmd+alt+v" &&
        k.command === "researchVoice.toggle" &&
        k.when.includes("!config.researchVoice.manual"),
    ),
  );
  assert.ok(
    keys
      .filter((k) => k.command === "researchVoice.hold")
      .every((k) => k.when === "isMac && config.researchVoice.manual"),
  );
  await commands.hold();
  assert.equal(spoken.length, end);
  settings.recognizer = "apple";
  await commands.start();
  assert.equal(spoken.at(-1).modelDirectory, undefined);
  assert.equal(spoken.at(-1).manual, false);
  const reopened = calls.length;
  hear({ text: "send draft" });
  await tick();
  assert.equal(calls.length, reopened);
  const activeIndex = spoken.length;
  await commands.hold();
  assert.equal(spoken.length, activeIndex);
  await commands.stop();
  settings.manual = true;
  await commands.hold();
  assert.equal(spoken.at(-2).manual, true);
  assert.deepEqual(spoken.at(-1), { op: "hold" });
  await commands.hold();
  assert.deepEqual(spoken.at(-1), { op: "hold" });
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
  const { commands, configuration } = require("../package.json").contributes;
  const names = [
    ...commands.map(({ title }) => title.replace(/^Voice Bridge: /, "")),
    ...Object.keys(configuration.properties),
  ];
  for (const file of ["README.md", "README.zh-CN.md"]) {
    const doc = readFileSync(
      require("node:path").join(__dirname, "..", file),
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
        "send",
        "pause",
        "discard",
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
    "src/extension.js",
    "src/workspace.js",
    "package.json",
    "src/launcher/main.swift",
    "src/launcher/Guide.swift",
    "src/native/main.swift",
    "src/native/HeadphoneControls.swift",
    "README.md",
    "docs/ARCHITECTURE.md",
    "docs/CHECKLIST.md",
  ]) {
    assert.doesNotMatch(
      require("node:fs").readFileSync(file, "utf8"),
      /\p{Script=Han}/u,
      file,
    );
  }
});

const projects = require("../src/workspace");
test("Workspace names survive reload, count two prompts only and keep state by project", async () => {
  const values = new Map();
  const state = {
    get: (k, fallback) => values.get(k) ?? fallback,
    update: (k, x) => values.set(k, x),
  };
  const shown = [],
    sent = [];
  const store = () => projects.projectStore(state, "one");
  const load = () =>
    projects.autoName(
      store(),
      async (prompts) => {
        sent.push(prompts);
        return "topic";
      },
      async (s) => s,
      (name) => shown.push(name),
      assert.fail,
    );
  await store().update("thread", "t");
  await load()("讨论 hypothesis");
  assert.deepEqual(sent, []);
  const record = load();
  await Promise.all([record("run a smoke test"), record("third")]);
  await load()("fourth");
  assert.deepEqual(sent, [["讨论 hypothesis", "run a smoke test"]]);
  assert.deepEqual(shown, ["topic"]);
  assert.equal(store().get("thread"), "t");
  assert.equal(store().get("namingPrompts"), undefined);
  assert.equal(projects.projectStore(state, "two").get("thread"), undefined);
});

test("Workspace files point to stable folders, limit words and never replace another project", async (t) => {
  const fs = require("node:fs/promises"),
    path = require("node:path");
  const root = await fs.mkdtemp(
    path.join(require("node:os").tmpdir(), "voice-projects-"),
  );
  t.after(() => fs.rm(root, { recursive: true, force: true }));
  const first = await projects.createProject(root),
    second = await projects.createProject(root);
  const save = (dir, text) => projects.saveWorkspace(dir, text, root);
  await assert.rejects(save(root, "test"));
  await assert.rejects(save(first, "../unsafe"));
  const name = await save(first, "Search Quality Test Today");
  assert.equal(name, "search_quality_test");
  assert.equal(await save(first, name), name);
  const other = await save(second, name);
  assert.notEqual(other, name);
  assert.match(other, /^[a-z]+(_[a-z]+){0,2}$/);
  for (const [title, dir] of [
    [name, first],
    [other, second],
  ]) {
    const file = JSON.parse(
      await fs.readFile(path.join(root, title + ".code-workspace"), "utf8"),
    );
    assert.equal(file.folders[0].name, title);
    assert.equal(path.resolve(root, file.folders[0].path), dir);
  }
});
