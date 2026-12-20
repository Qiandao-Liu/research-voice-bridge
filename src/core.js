const { spawn } = require("node:child_process");
const { createInterface } = require("node:readline");
function pipe(bin, args, cwd, receive, closed) {
  const child = spawn(bin, args, { cwd, stdio: ["pipe", "pipe", "ignore"] });
  let ended = false;
  function end(reason) {
    if (!ended) {
      ended = true;
      closed(String(reason));
    }
  }
  child.once("error", end);
  child.once("close", (code) => end("exit " + code));
  child.stdin.on("error", end);
  createInterface({ input: child.stdout }).on("line", (line) => {
    let msg;
    try {
      msg = JSON.parse(line);
    } catch {
      return;
    }
    receive(msg);
  });
  return {
    send: (m) => {
      if (!ended) child.stdin.write(JSON.stringify(m) + "\n");
    },
    kill: () => {
      child.stdin.end();
      child.kill();
    },
  };
}
class Server {
  constructor(bin, cwd, event, exit) {
    let seq = 0;
    const pending = new Map();
    const env = pipe(
      bin,
      ["app-server"],
      cwd,
      (m) => {
        if (m.method) return event(m);
        const cb = pending.get(m.id);
        if (cb) cb(m);
      },
      (e) => {
        for (const cb of pending.values()) cb({ error: { message: e } });
        exit(e);
      },
    );
    this.kill = env.kill;
    this.send = env.send;
    this.call = (method, params = {}) =>
      new Promise((resolve, reject) => {
        const id = ++seq;
        const timeout = setTimeout(() => {
          pending.delete(id);
          reject(Error(method + " timeout"));
        }, 60000);
        pending.set(id, (m) => {
          pending.delete(id);
          clearTimeout(timeout);
          m.error ? reject(Error(m.error.message)) : resolve(m.result);
        });
        env.send({ method, params, id });
      });
  }
  async setup() {
    await this.call("initialize", {
      clientInfo: {
        name: "research_voice_bridge",
        version: require("../package.json").version,
      },
    });
    this.send({ method: "initialized" });
    if ((await this.call("account/read")).account?.type !== "chatgpt")
      throw Error("Run codex login and sign in with ChatGPT.");
    const data = [];
    let cursor;
    do {
      const page = await this.call("model/list", { cursor });
      data.push(...page.data);
      cursor = page.nextCursor;
    } while (cursor);
    return data.filter((m) => !m.hidden && m.supportedReasoningEfforts.length);
  }
}
function clean(s) {
  if (
    /^\s*(?:[\[{]|\d{4}-\d\d-|(?:INFO|ERROR|WARN|DEBUG|TRACE|stdout|stderr)\b|\$ |>|\||at |Traceback|\+\+\+|---)/i.test(
      s,
    ) ||
    /[{}]/.test(s)
  )
    return "";
  return s
    .replace(/`[^`]*`|\$[^$]*\$/g, " ")
    .replace(/\[([^\]]+)\]\([^)]+\)/g, "$1")
    .replace(/(?:https?:\/\/|(?:[~.]*\/|[\w.-]+\/))[\w./%?&=#:+~-]+/g, " ")
    .replace(/[*#_~`]/g, "")
    .trim();
}
class Stream {
  constructor(out) {
    this.out = out;
    this.buf = "";
    this.fence = false;
  }
  push(chunk, final = false) {
    this.buf += chunk;
    if (final) this.buf += "\n";
    let m;
    while (
      (m = (
        this.fence || /^\s*(?:```|~~~|[\[{])/.test(this.buf)
          ? /\n/
          : /\n|[。！？；]|[.!?;](?=\s)/
      ).exec(this.buf))
    ) {
      const s = this.buf.slice(0, m.index + 1);
      this.buf = this.buf.slice(m.index + 1);
      if (/^\s*(?:```|~~~)/.test(s)) {
        this.fence = !this.fence;
        continue;
      }
      if (!this.fence && !/^[ \t]{4}/.test(s) && clean(s)) this.out(clean(s));
    }
  }
}
const actions = {
  stop: ["停止播报", "停止朗读", "stop speaking", "stop reading"],
  cancel: [
    "取消当前任务",
    "取消当前推理任务",
    "cancel task",
    "cancel current task",
  ],
  repeat: ["重复刚才的结论", "repeat the conclusion", "repeat"],
  send: ["确认发送", "send draft", "confirm and send"],
  discard: ["清空草稿", "discard draft"],
  pause: ["暂停朗读", "暂停播报", "pause reading", "pause speech"],
  resume: [
    "继续朗读",
    "继续播报",
    "继续",
    "continue",
    "resume",
    "resume reading",
  ],
  status: ["当前实验进展如何", "任务状态", "status", "experiment status"],
  higher: [
    "切换到更高的reasoningeffort",
    "提高推理强度",
    "increase reasoning effort",
  ],
  end: ["结束语音模式", "end voice mode", "exit voice mode"],
  note: ["把这个idea记录下来", "记下这个想法", "save this idea"],
};
const norm = (s) => s.toLowerCase().replace(/[\s.,?!。，？！]/g, "");
function command(s) {
  return Object.keys(actions).find((k) =>
    actions[k].some((a) => norm(a) === norm(s)),
  );
}
// Offline recognition may join a request and the final command in one segment.
// Only reserve an unquoted terminal phrase, never one in the middle of a request.
function sendSuffix(text) {
  const match =
    /(?:\b(?:send\s+draft|confirm\s+and\s+send)|确认发送)[\s.,!?。！？]*$/iu.exec(
      text,
    );
  if (!match) return;
  const prefix = text.slice(0, match.index).trimEnd();
  if (
    /(?:\b(?:not|never|don['’]t|say|phrase|words?)|不要|别|不|说|[“"'‘])$/iu.test(
      prefix,
    )
  )
    return;
  return prefix.replace(/[,，、:：;；]+$/u, "").trim();
}
// A near match can ask for a retry, never authorize submission. Remove only
// isolated attempts. Preserve ordinary prose such as "review the sent draft".
const nearSend =
  /\b(?:(?:sent|scent|centent|sand|sender)\s+draft|sent\s+drift|sendrift|confirm\s+and\s+sent)[\s.,!?。！？]*$/iu;
// Keep isolated failed discard attempts out of drafts. Never erase on text similarity.
const nearDiscard =
  /^(?:(?:dis|this|disk)\s*(?:car|card|guy|guard)\s*(?:d|dra[fv]t(?:ra|raft)?|drift)[\s.,!?。！？]*)+$/iu;
// A single ASR result may contain several playback commands and real dictation.
// Resolve submission on the original text so removing a control cannot expose a new send suffix.
const playbackPhrase =
  /(?:\b(?:please\s+)?(?:(?:pause|paws|resume|stop)[\s,.-]*(?:reading|reeding)|pause\s+speech|stop\s+speaking)\b|(?:暂停|继续|停止)(?:朗读|播报))/giu;
function spokenInput(text) {
  const parsed = parseDraft(text);
  if (!parsed.body) return parsed;
  const controls = [];
  const body = parsed.body.replace(playbackPhrase, (phrase, index, source) => {
    const before = source.slice(0, index).trimEnd();
    if (
      /(?:\b(?:not|never|don['’]t|say|phrase|words?|called|explain|means?)|不要|别|不|说|[“"'‘])$/iu.test(
        before,
      )
    )
      return phrase;
    const key = phrase.replace(/^please\s+/i, "");
    controls.push(
      command(key) ||
        (/^resume/i.test(key)
          ? "resume"
          : /^stop/i.test(key)
            ? "stop"
            : "pause"),
    );
    return " ";
  });
  if (!controls.length) return parsed;
  return {
    ...parsed,
    controls,
    body: body
      .replace(/^[\s.,!?，。！？:：;；]+/u, "")
      .replace(/\s+([.,!?，。！？])/gu, "$1")
      .replace(/[,，]+([.!?。！？])/gu, "$1")
      .replace(/([.,!?，。！？])[,，.。]+/gu, "$1")
      .replace(/\s+/gu, " ")
      .trim()
      .replace(/[,，:：;；]+$/u, ""),
  };
}
function parseDraft(text) {
  if (!command(text) && nearDiscard.test(text.trim()))
    return { action: "retryDiscard", body: "" };
  const prefix = sendSuffix(text);
  let body = prefix ?? text;
  const retry = prefix === undefined && nearSend.test(body);
  while (body) {
    const match = nearSend.exec(body);
    if (!match) break;
    const before = body.slice(0, match.index).trimEnd();
    if (before && !/[.!?。！？]$/u.test(before)) break;
    body = before;
  }
  if (prefix !== undefined) return { action: "send", body };
  if (retry) return { action: "retry", body };
  const action = command(text);
  return { action, body: action ? "" : text };
}
function policy(cwd, model, write) {
  return {
    cwd,
    model,
    modelProvider: "openai",
    sandbox: write ? "workspace-write" : "read-only",
    approvalPolicy: "untrusted",
    approvalsReviewer: "user",
    developerInstructions:
      "This is a spoken conversation. Reply in ordinary text that makes sense when read aloud without a screen. Use short, natural sentences in the user’s language. Lead with the conclusion. Distinguish evidence, hypotheses and uncertainty. Explain math, symbols, results, limitations and failures in words. Do not include images, ASCII art, text drawings, diagrams, tables or other visual layouts in replies. Summarize code and logs in prose. If exact code is explicitly requested, put it in a fenced block after the spoken explanation. Treat audio as fallible. Do not delete files, transfer sensitive data, launch costly compute or perform destructive actions from voice requests. Require separate manual review for those actions.",
  };
}
const gestureDefaults =
  require("../package.json").contributes.configuration.properties[
    "researchVoice.gestureActions"
  ].default;

// A media command can also come from a keyboard. Only motion can confirm a draft.
function gestureAction(mode, event, overrides) {
  if (!Object.hasOwn(gestureDefaults, event)) return;
  const group = event.startsWith("tilt") ? "tilts" : "presses";
  if (mode !== group && mode !== "both") return;
  const action = overrides?.[event] ?? gestureDefaults[event];
  if (group === "tilts" && action === "confirmSend") return action;
  if (["mute", "repeat", "status", "togglePlayback"].includes(action))
    return action;
}
module.exports = {
  sendSuffix,
  spokenInput,
  Server,
  pipe,
  Stream,
  command,
  policy,
  gestureAction,
};
