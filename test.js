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
test("simulated 10 rounds, interruption, queue, approvals, recovery", async () => {
  const commands = {},
    calls = [],
    spoken = [],
    responses = [],
    state = new Map(),
    subs = [];
  let event, hear;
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
      getConfiguration: () => ({
        get: (k) => (k === "terms" ? "Codex" : undefined),
      }),
    },
    env: {},
    extensions: { getExtension() {} },
    StatusBarAlignment: {},
    window: {
      createOutputChannel: () => ({ appendLine() {} }),
      createStatusBarItem: () => ({ show() {} }),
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
  await commands.start();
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
  hear({ text: "increase reasoning effort" });
  await tick();
  hear({ text: "test" });
  await tick();
  assert.equal(calls.at(-1).p.effort, "xhigh");
  hear({ barge: "yes" });
  hear({ text: "停止播报" });
  await tick();
  assert.equal(spoken.at(-1).op, "stop");
  assert(!calls.some((x) => x.method === "turn/interrupt"));
  event("item/commandExecution/requestApproval", {}, 42);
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
  await commands.stop();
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

    // In both guides, the first two columns of the controls table are spoken phrases.
    const table = doc
      .split("\n\n")
      .find((part) => part.startsWith("| English | 中文 |"));
    assert.ok(table, file + " is missing its voice controls table");
    const actions = new Set();
    for (const row of table.split("\n").slice(2)) {
      const [, english, chinese] = row.split("|");
      const action = core.command(english);
      assert.ok(action, file + " has an unknown phrase " + english);
      assert.equal(core.command(chinese), action, file + " mismatched " + row);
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
