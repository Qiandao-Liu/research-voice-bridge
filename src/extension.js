const v = require("vscode"),
  fs = require("node:fs"),
  path = require("node:path");
const {
  Server,
  pipe,
  spokenInput,
  Stream,
  policy,
  gestureAction,
} = require("./core");
const companion = require("./companion");
const projects = require("./workspace");
exports.activate = (ctx) => {
  const win = v.window,
    cfg = (k) => v.workspace.getConfiguration("researchVoice").get(k);
  const cwd = v.workspace.workspaceFolders?.[0]?.uri.fsPath;
  const id =
    !v.env.remoteName &&
    v.workspace.workspaceFolders?.length === 1 &&
    projects.projectId(cwd);
  const store = id
    ? projects.projectStore(ctx.globalState, id)
    : ctx.workspaceState;
  const log = win.createOutputChannel("Research Voice"),
    bar = win.createStatusBarItem(v.StatusBarAlignment.Left, 10);
  const print = (s) => log.appendLine(s);
  const nameProject =
    id &&
    projects.autoName(
      store,
      (prompts) => projects.suggestName(binary(), prompts),
      (suggestion) => projects.saveWorkspace(cwd, suggestion),
      async (name) => {
        print("Workspace named " + name);
        display?.update();
        if (
          v.workspace.workspaceFile ||
          v.workspace.workspaceFolders?.[0]?.uri.fsPath !== cwd
        )
          return;
        const settings = v.workspace.getConfiguration("window");
        if (settings.inspect("title")?.workspaceValue === undefined) {
          await settings.update(
            "title",
            name + " — ${activeEditorShort}",
            v.ConfigurationTarget.Workspace,
          );
        }
      },
      (e) => print("Workspace naming: " + e.message),
    );
  const chat = new companion.Conversation();
  let sequence = 0,
    display,
    preview = "",
    preparing = "",
    notice = "",
    thinkingTimer,
    request;
  function cue(name) {
    if (cfg("soundCues") !== false) audio?.send({ op: "cue", name });
  }
  function snapshot() {
    return {
      projectName: id ? store.get("name") : undefined,
      messages: chat.recent(),
      draft: companion.tail([...draft, preview].filter(Boolean).join(" ")),
      pending: companion.tail(
        [turn === "starting" ? currentPrompt : "", preparing, ...queue]
          .filter(Boolean)
          .join("\n"),
      ),
      approval: reviews.size > 0,
      retryHint: /^(Not sent|Draft kept)/.test(notice) ? notice : "",
      status: reviews.size
        ? "Approval required in VS Code"
        : notice ||
          (preparing
            ? "Preparing to send…"
            : turn
              ? stage
              : paused
                ? "Speech paused"
                : speaking
                  ? "Speaking"
                  : audio
                    ? state
                    : "Voice off"),
      mic: audio ? state : "Click Voice in VS Code or press ⌘⌥V",
      playback: paused ? "Paused" : speaking ? "Speaking" : "",
      speed: cfg("speed") ?? 1,
      queued: queue.length,
      model: model || "",
    };
  }
  function stopThinking() {
    clearInterval(thinkingTimer);
    thinkingTimer = undefined;
  }
  function accepted(token, id) {
    if (token !== request || !turn || token.accepted) return;
    token.accepted = true;
    turn = id;
    chat.add("You", currentPrompt);
    stage = "Thinking";
    cue("thinking");
    thinkingTimer = setInterval(() => {
      if (
        stage === "Thinking" &&
        !speaking &&
        !paused &&
        !reviews.size &&
        !preparing
      )
        cue("waiting");
    }, 12000);
    thinkingTimer.unref();
    render();
  }
  let currentPrompt;
  const profilePath = path.join(
    ctx.globalStorageUri.fsPath,
    "voice-commands-v1.json",
  );
  let training,
    audio,
    server,
    connected,
    thread,
    models,
    model,
    effort,
    turn,
    route = "",
    state = "",
    speaking = false,
    paused = false,
    muted = false,
    last = "",
    answer = "",
    stage = "",
    count = 0,
    started;
  const draft = [];
  let armedTilt, tiltTimer, tiltDeadline;
  function disarm() {
    clearTimeout(tiltTimer);
    armedTilt = undefined;
  }
  function clearDraft() {
    disarm();
    draft.length = 0;
    render();
  }
  async function sendDraft() {
    if (preparing) return;
    if (!draft.length) {
      notice = "Draft is empty";
      cue("empty");
      render();
      return;
    }
    const source = audio;
    preparing = draft.join(" ");
    notice = "";
    const text = preparing;
    clearDraft();
    // Drop the old playback queue only once the follow-up is confirmed.
    mute();
    cue("prepare");
    // Let the first cue and local preview register before the network request.
    await new Promise((resolve) => setTimeout(resolve, 340));
    if (source !== audio || !preparing) return;
    preparing = "";
    await input(text);
  }
  const queue = [],
    streams = new Map(),
    reviews = new Map();
  function render() {
    display?.update();
    bar.text =
      "$(mic) " +
      (paused
        ? "Speech paused"
        : speaking
          ? "Speaking"
          : audio
            ? state
            : "Voice") +
      (preparing ? " · Preparing to send…" : "") +
      (armedTilt
        ? " · Tilt again to send"
        : draft.length
          ? " · Draft ready"
          : "") +
      (reviews.size ? " · Approval required" : turn ? " · " + stage : "");
    bar.tooltip = [route, state, model, effort, thread].join(" ");
    bar.command =
      "researchVoice." + (reviews.size ? "review" : audio ? "stop" : "start");
    bar.show();
  }
  function say(text) {
    audio?.send({ op: "say", text });
  }
  function mute() {
    muted = true;
    audio?.send({ op: "stop" });
  }
  function stop() {
    const wizard = training;
    training = null;
    wizard?.kill();
    const a = audio;
    audio = null;
    a?.kill();
    speaking = paused = false;
    state = preview = preparing = notice = "";
    clearDraft();
  }
  function fail(e) {
    notice = "Error · " + e.message;
    cue("error");
    render();
    print(String(e));
    say("Something went wrong. Check the transcript.");
    win.showErrorMessage("Voice Bridge · " + e.message);
  }
  const run = (fn) => Promise.resolve().then(fn).catch(fail);
  function binary() {
    const explicit = cfg("codexPath");
    if (explicit) return explicit;
    const ext = v.extensions.getExtension("openai.chatgpt");
    const bin = ext && path.join(ext.extensionPath, "bin/macos-aarch64/codex");
    return bin && fs.existsSync(bin)
      ? bin
      : fs.existsSync("/opt/homebrew/bin/codex")
        ? "/opt/homebrew/bin/codex"
        : "codex";
  }
  const levels = (m) =>
    m.supportedReasoningEfforts.map((x) => x.reasoningEffort);
  function checkWorkspace() {
    if (
      !cwd ||
      v.env.remoteName ||
      process.platform !== "darwin" ||
      process.arch !== "arm64" ||
      !v.workspace.isTrusted
    )
      throw Error("Open a trusted local workspace on an Apple Silicon Mac.");
  }
  async function connect() {
    checkWorkspace();
    if (connected) return connected;
    const s = (server = new Server(
      binary(),
      cwd,
      (m) => {
        if (server === s) event(m);
      },
      (e) => {
        if (server !== s) return;
        stopThinking();
        server = connected = thread = turn = null;
        reviews.clear();
        queue.length = 0;
        stop();
        fail(Error("Codex disconnected " + e));
      },
    ));
    connected = s
      .setup()
      .then((ms) => {
        models = ms;
        const m =
          ms.find((x) => x.model === store.get("model")) ||
          ms.find((x) => x.isDefault) ||
          ms[0];
        if (!m) throw Error("No models available");
        model = m.model;
        effort = levels(m).includes(store.get("effort"))
          ? store.get("effort")
          : m.defaultReasoningEffort;
        render();
      })
      .catch((e) => {
        if (server === s) {
          server = connected = null;
          s.kill();
        }
        throw e;
      });
    return connected;
  }
  let opening;
  async function open(id = store.get("thread")) {
    await connect();
    if (opening) return opening;
    if (thread) return;
    opening = (async () => {
      const opts = policy(cwd, model, cfg("workspaceWrite"));
      const r = await server.call(
        id ? "thread/resume" : "thread/start",
        id ? { ...opts, threadId: id } : opts,
      );
      if (
        r.sandbox.type !==
          (cfg("workspaceWrite") ? "workspaceWrite" : "readOnly") ||
        r.approvalPolicy !== "untrusted" ||
        r.approvalsReviewer !== "user" ||
        r.modelProvider !== "openai" ||
        fs.realpathSync(r.thread.cwd) !== fs.realpathSync(cwd) ||
        fs.realpathSync(r.cwd) !== fs.realpathSync(cwd)
      )
        throw Error(
          "Unexpected sandbox, provider, approval policy or workspace",
        );
      if (r.thread.turns.some((t) => t.status === "inProgress"))
        throw Error("Thread is already running");
      thread = r.thread.id;
      store.update("thread", thread);
      chat.reset();
      print("Thread " + thread);
      for (const t of r.thread.turns)
        for (const i of t.items) {
          if (i.type === "userMessage") {
            const text = i.content.map((x) => x.text || "").join(" ");
            print("You › " + text);
            chat.add("You", text);
          }
          if (i.type === "agentMessage") {
            last = i.text;
            chat.add("Codex", last);
            print("Codex › " + last);
          }
        }
      render();
    })();
    try {
      await opening;
    } finally {
      opening = null;
    }
  }
  function speakText(text) {
    new Stream(say).push(text, true);
  }
  function status() {
    const seconds = Math.floor((Date.now() - started) / 1000);
    const s = reviews.size
      ? "Waiting for approval in VS Code."
      : turn
        ? `${stage}. ${seconds} ${seconds === 1 ? "second" : "seconds"} elapsed. ${queue.length} queued.`
        : "No task is running.";
    say(s);
    print(s);
  }
  async function cancel() {
    if (turn && turn !== "starting") {
      queue.length = 0;
      await server.call("turn/interrupt", { threadId: thread, turnId: turn });
    } else status();
  }
  function higher() {
    const list = levels(models.find((x) => x.model === model));
    effort = list[Math.min(list.indexOf(effort) + 1, list.length - 1)];
    store.update("effort", effort);
    render();
    say("Reasoning effort for the next turn is " + effort);
  }
  async function input(text, voice = false) {
    if (voice) {
      text = text.trim();
      if (!text) return;
      disarm();
      notice = preview = "";
      const { action, body, controls = [] } = spokenInput(text);
      for (const op of controls) {
        if (op === "stop") mute();
        else audio?.send({ op });
      }
      if (body) draft.push(body);
      if (action) {
        print("Voice command › " + action);
        render();
      }
      switch (action) {
        case "retryDiscard":
        case "retry":
          notice =
            action === "retryDiscard"
              ? "Draft kept · Say “discard draft” on its own"
              : "Not sent · Check the draft and say “confirm and send”";
          cue("error");
          render();
          return;
        case "send":
          return sendDraft();
        case "discard":
          return clearDraft();
        case "pause":
        case "resume":
          return audio?.send({ op: action });
        case "stop":
          return mute();
        case "end":
          return stop();
        case "status":
          return status();
        case "cancel":
          return cancel();
        case "higher":
          return higher();
        case "repeat":
          if (!answer && !last) return;
          audio?.send({ op: "stop" });
          return speakText(answer || last);
        case "note": {
          const notes = store.get("notes", []);
          if (last) {
            await store.update("notes", [
              ...notes,
              { thread, date: new Date().toISOString(), text: last },
            ]);
            say("Saved the last response to research notes.");
          } else say("No response to save yet.");
          return;
        }
      }
      // Silence only produces a local fragment. Manual release is an explicit send.
      if (body && cfg("manual")) return sendDraft();
      render();
      return;
    }
    await open();
    queue.push(text);
    if (turn) {
      render();
      return say("Request queued.");
    }
    await pump();
  }
  async function pump() {
    if (turn || !queue.length) return;
    turn = "starting";
    const token = (request = { accepted: false, sequence: ++sequence });
    stage = "Sending…";
    notice = "";
    started = Date.now();
    answer = "";
    muted = false;
    count = 0;
    streams.clear();
    const text = (currentPrompt = queue.shift());
    print("You › " + text);
    print(model + " · " + effort);
    render();
    try {
      const r = await server.call("turn/start", {
        threadId: thread,
        model,
        effort,
        input: [{ type: "text", text }],
      });
      accepted(token, r.turn.id);
    } catch (e) {
      if (token !== request || token.accepted) return;
      chat.add("Unconfirmed", text);
      stopThinking();
      turn = null;
      queue.length = 0;
      render();
      throw e;
    }
  }
  async function review() {
    const m = reviews.values().next().value;
    if (!m) return;
    const p = m.params;
    const choice = await win.showWarningMessage(
      m.method,
      { modal: true, detail: JSON.stringify(p, null, 2) },
      "Approve once",
      "Decline",
    );
    if (choice && reviews.delete(m.id)) {
      server.send({
        id: m.id,
        result: { decision: choice === "Approve once" ? "accept" : "decline" },
      });
      render();
    }
  }
  function event(m) {
    const p = m.params || {},
      i = p.item;
    if (m.id != null) {
      if (
        p.threadId === thread &&
        turn &&
        [
          "item/commandExecution/requestApproval",
          "item/fileChange/requestApproval",
        ].includes(m.method)
      ) {
        reviews.set(m.id, m);
        print("Pending › " + m.method);
        say("Waiting for approval in VS Code.");
        render();
      } else
        server.send({
          id: m.id,
          error: {
            code: -32601,
            message: "Unsupported request. No permission granted.",
          },
        });
      return;
    }
    if (p.threadId !== thread || !turn) return;
    if (m.method === "turn/started" && turn === "starting")
      accepted(request, p.turn.id);
    if (p.turnId && turn !== "starting" && p.turnId !== turn) return;
    function stream(id) {
      if (!streams.has(id))
        streams.set(
          id,
          new Stream((s) => {
            if (!muted && (!cfg("brief") || count++ < 2)) say(s);
          }),
        );
      return streams.get(id);
    }
    switch (m.method) {
      case "serverRequest/resolved":
        reviews.delete(p.requestId);
        break;
      case "item/started":
        if (
          ["commandExecution", "fileChange", "mcpToolCall"].includes(i.type) &&
          stage !== "Running a tool"
        ) {
          stage = "Running a tool";
          if (!muted) say(stage);
        }
        break;
      case "item/agentMessage/delta":
        stopThinking();
        stage = "Responding";
        chat.reply(request.sequence + "-" + p.itemId, p.delta);
        stream(p.itemId).push(p.delta);
        break;
      case "item/completed":
        if (i.type === "agentMessage") {
          stopThinking();
          stage = "Responding";
          chat.reply(request.sequence + "-" + i.id, i.text, true);
          const seen = streams.has(i.id);
          stream(i.id).push(seen ? "" : i.text, true);
          answer = i.text;
          last = i.text;
          print("Codex › " + last);
        } else if (i.type === "commandExecution") {
          stage = "Analyzing results";
          print("Command › " + i.status + " " + i.command);
        }
        break;
      case "error":
        print(p.error.message);
        stage = p.willRetry ? "Retrying connection" : "Request failed";
        if (!muted) say(stage);
        break;
      case "turn/completed":
        stopThinking();
        if (p.turn.status !== "completed") {
          notice =
            p.turn.status === "interrupted"
              ? "Task interrupted"
              : "Task failed · Check VS Code";
          cue("error");
        }
        print(p.turn.status + " " + (p.turn.error?.message || ""));
        if (!muted && p.turn.status !== "completed")
          say(
            p.turn.status === "interrupted"
              ? "Task interrupted."
              : "Task failed.",
          );
        turn = null;
        reviews.clear();
        if (p.turn.status === "completed") {
          if (nameProject && cfg("autoNameWorkspace"))
            nameProject(currentPrompt);
          run(pump);
        } else queue.length = 0;
        break;
    }
    render();
  }
  async function workspace() {
    const choice = await win.showQuickPick([
      { label: "New research folder", fresh: true },
      { label: "Existing folder", fresh: false },
    ]);
    if (!choice) return;
    let uri;
    if (choice.fresh) {
      uri = v.Uri.file(await projects.createProject());
    } else {
      const picked = await win.showOpenDialog({
        canSelectFolders: true,
        canSelectFiles: true,
        filters: { "VS Code workspaces": ["code-workspace"] },
        canSelectMany: false,
      });
      if (!picked) return;
      uri = picked[0];
    }
    await v.commands.executeCommand("vscode.openFolder", uri, true);
  }
  async function setSpeed(speed) {
    if (!companion.speeds.includes(speed)) return;
    await v.workspace
      .getConfiguration("researchVoice")
      .update("speed", speed, v.ConfigurationTarget.Global);
  }
  async function chooseSpeed() {
    const selected = await win.showQuickPick(
      companion.speeds.map((speed) => ({
        speed,
        label: speed + "×",
        description: speed === (cfg("speed") ?? 1) ? "Current" : "",
      })),
      { title: "Reading speed" },
    );
    if (selected) await setSpeed(selected.speed);
  }
  async function configureAirPods() {
    const option = await win.showQuickPick(
      [
        {
          label: "Head tilts only (two right tilts send a draft)",
          mode: "tilts",
        },
        { label: "Presses only", mode: "presses" },
        {
          label: "Presses and head tilts (two right tilts send a draft)",
          mode: "both",
        },
        { label: "Off", mode: "off" },
      ],
      {
        title:
          "AirPods · Media keys can affect playback. Head tilts require Motion access.",
      },
    );
    if (!option) return;
    await v.workspace
      .getConfiguration("researchVoice")
      .update("airPodsControls", option.mode, v.ConfigurationTarget.Global);
  }
  function gesture(event, busy = false) {
    const action = gestureAction(
      cfg("airPodsControls"),
      event,
      cfg("gestureActions"),
    );
    if (action === "confirmSend") {
      if (busy || !draft.length || cfg("manual")) {
        disarm();
        return;
      }
      if (armedTilt === event && Date.now() <= tiltDeadline)
        return sendDraft().catch(fail);
      disarm();
      armedTilt = event;
      tiltDeadline = Date.now() + 5000;
      tiltTimer = setTimeout(() => {
        disarm();
        render();
      }, 5000);
      return;
    }
    disarm();
    if (!action) return;
    if (action === "togglePlayback")
      return audio.send({ op: "togglePlayback" });
    print("AirPods › " + event + " → " + action);
    if (action === "mute") return mute();
    if (action === "repeat" && !last) return;
    // Replace queued speech so the requested information is heard immediately.
    audio.send({ op: "stop" });
    if (action === "status") status();
    else if (action === "repeat") speakText(last);
  }
  function requireIdle() {
    if (audio || training)
      throw Error(
        "Finish setup or stop voice mode first. Send any draft you want to keep before stopping.",
      );
  }
  function calibrate(first = false) {
    checkWorkspace();
    requireIdle();
    fs.mkdirSync(path.dirname(profilePath), { recursive: true, mode: 0o700 });
    // This process has no path to input(), draft handling, or the Codex server.
    const wizard = (training = pipe(
      ctx.asAbsolutePath("Voice.app/Contents/MacOS/Voice"),
      [],
      cwd,
      (m) => {
        if (training !== wizard || (!m.setup && !m.error)) return;
        training = null;
        wizard.kill();
        if (m.error) return fail(Error(m.error));
        if (first && ["skipped", "saved"].includes(m.setup)) return run(start);
        if (m.setup === "saved")
          win.showInformationMessage(
            "Voice Bridge · Voice profile saved. Start listening to use it.",
          );
      },
      (e) => {
        if (training !== wizard) return;
        training = null;
        fail(Error("Voice setup " + e));
      },
    ));
    wizard.send({
      op: "calibrate",
      first,
      profilePath,
      modelDirectory: ctx.asAbsolutePath("offline"),
      device: cfg("device"),
    });
  }
  async function resetVoice() {
    requireIdle();
    const answer = await win.showWarningMessage(
      "Delete the local voice profile? Setup will appear next time you start hands-free listening.",
      { modal: true },
      "Delete",
    );
    if (answer !== "Delete") return;
    requireIdle();
    fs.rmSync(profilePath, { force: true });
  }
  async function start() {
    if (!cwd) return workspace();
    if (training || audio) return;
    if (
      !cfg("manual") &&
      cfg("recognizer") === "mixed" &&
      !fs.existsSync(profilePath)
    )
      return calibrate(true);
    await open();
    if (audio || training) return;
    notice = "";
    state = "Connecting…";
    const a = (audio = pipe(
      ctx.asAbsolutePath("Voice.app/Contents/MacOS/Voice"),
      [],
      cwd,
      (m) => {
        if (audio !== a) return;
        if (m.error) {
          stop();
          return fail(Error(m.error));
        }
        if (m.route) {
          disarm();
          route = m.route;
          print(route);
        }
        if (m.state) {
          state = m.state;
          print(state);
        }
        if (m.preview !== undefined) preview = m.preview;
        if (m.speaking) {
          paused = m.speaking === "paused";
          speaking = m.speaking === "yes";
        }
        if (m.controls) print("AirPods › " + m.controls);
        if (m.gesture) gesture(m.gesture);
        if (m.busyGesture) gesture(m.busyGesture, true);
        if (m.text) input(m.text, true).catch(fail);
        render();
      },
      (e) => {
        if (audio === a) {
          stop();
          fail(Error("Audio " + e));
        }
      },
    ));
    a.send({
      op: "start",
      profilePath,
      manual: cfg("manual"),
      soundCues: cfg("soundCues") !== false,
      modelDirectory:
        cfg("recognizer") === "mixed"
          ? ctx.asAbsolutePath("offline")
          : undefined,
      ...Object.fromEntries(
        [
          "device",
          "airPodsControls",
          "locale",
          "silence",
          "speed",
          "rate",
          "volume",
          "chineseVoice",
          "englishVoice",
        ].map((k) => [k, cfg(k)]),
      ),
      terms: cfg("terms").split(","),
    });
    render();
  }
  async function change(fresh) {
    await connect();
    if (turn || opening) throw Error("Wait for the current turn to finish.");
    let id = null;
    if (!fresh) {
      const r = await server.call("thread/list", {
        cwd,
        limit: 100,
        sourceKinds: ["vscode", "cli", "appServer"],
      });
      const item = await win.showQuickPick(
        r.data
          .filter((t) => t.cwd === cwd)
          .map((t) => ({
            label: t.name || t.preview || t.id,
            description: t.id,
          })),
      );
      if (!item) return;
      id = item.description;
    }
    if (turn || opening) return;
    stop();
    thread = null;
    last = answer = "";
    await open(id);
  }
  const actions = {
    workspace,
    toggle: () => (audio ? stop() : start()),
    speed: chooseSpeed,
    airPods: configureAirPods,
    calibrate,
    resetVoice,
    start,
    stop,
    status,
    cancel,
    mute,
    review,
    show: () => log.show(),
    fresh: () => change(true),
    resume: () => change(false),
    notes: async () =>
      win.showTextDocument(
        await v.workspace.openTextDocument({
          language: "markdown",
          content: store
            .get("notes", [])
            .map((n) => "## " + n.date + " · " + n.thread + "\n\n" + n.text)
            .join("\n\n"),
        }),
      ),
    hold: async () => {
      if (!cfg("manual")) return;
      if (!audio) await start();
      audio?.send({ op: "hold" });
    },
    ask: async () => {
      const s = await win.showInputBox({
        prompt: "Codex · " + (thread || "Research"),
      });
      if (s) {
        if (paused) mute();
        await input(s);
      }
    },
    model: async () => {
      await connect();
      const m = await win.showQuickPick(
        models.map((m) => ({ label: m.displayName, description: m.model, m })),
      );
      if (!m) return;
      const e = await win.showQuickPick(levels(m.m));
      if (!e) return;
      model = m.m.model;
      effort = e;
      await Promise.all([
        store.update("model", model),
        store.update("effort", e),
      ]);
      render();
    },
  };
  const project =
    v.workspace.workspaceFile || v.workspace.workspaceFolders?.[0]?.uri;
  if (
    project?.scheme === "file" &&
    v.workspace.isTrusted &&
    !v.env.remoteName
  ) {
    const report = (e) => print("Companion unavailable · " + e.message);
    try {
      display = companion.listen(
        project.fsPath,
        snapshot,
        report,
        undefined,
        setSpeed,
      );
      ctx.subscriptions.push(display);
    } catch (e) {
      report(e);
    }
  }
  for (const [key, fn] of Object.entries(actions))
    ctx.subscriptions.push(
      v.commands.registerCommand("researchVoice." + key, () => run(fn)),
    );
  ctx.subscriptions.push(
    v.workspace.onDidChangeConfiguration((change) => {
      if (change.affectsConfiguration("researchVoice.speed")) {
        audio?.send({ op: "speed", speed: cfg("speed") ?? 1 });
        render();
      }
      if (audio && change.affectsConfiguration("researchVoice.manual")) {
        stop();
        win.showInformationMessage(
          "Voice mode changed. Start listening again to use the new mode.",
        );
      }
      if (
        change.affectsConfiguration("researchVoice.gestureActions") ||
        change.affectsConfiguration("researchVoice.airPodsControls")
      ) {
        disarm();
        render();
      }
      if (change.affectsConfiguration("researchVoice.airPodsControls")) {
        audio?.send({ op: "controls", mode: cfg("airPodsControls") });
      }
    }),
  );
  ctx.subscriptions.push(log, bar, {
    dispose() {
      stopThinking();
      stop();
      const s = server;
      server = null;
      s?.kill();
    },
  });
  render();
};
