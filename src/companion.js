const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const net = require("node:net");
const { createHash, randomUUID } = require("node:crypto");

// The only inbound message is a one-byte reading speed in tenths.
const speeds =
  require("../package.json").contributes.configuration.properties[
    "researchVoice.speed"
  ].enum;
function listen(project, snapshot, report, home = os.homedir(), setSpeed) {
  const viewers = new Set();
  let timer,
    disposed = false;
  const directory = path.join(home, ".research-voice-bridge");
  fs.mkdirSync(directory, { recursive: true, mode: 0o700 });
  const stat = fs.lstatSync(directory);
  if (!stat.isDirectory() || stat.uid !== process.getuid() || stat.mode & 0o077)
    throw Error("The companion directory must be private.");
  const key = createHash("sha256")
    .update(fs.realpathSync.native(project).normalize("NFC"))
    .digest("hex")
    .slice(0, 24);
  const file = path.join(
    directory,
    key + "-" + randomUUID().slice(0, 8) + ".sock",
  );
  if (Buffer.byteLength(file) >= 104)
    throw Error("Companion path is too long.");
  function send(socket, frame) {
    if (socket.writableLength > 1024 * 1024) return socket.destroy();
    socket.write(frame);
  }
  const server = net.createServer((socket) => {
    if (disposed || viewers.size >= 4) return socket.destroy();
    viewers.add(socket);
    socket.on("error", () => socket.destroy());
    socket.on("close", () => viewers.delete(socket));
    socket.on("data", (bytes) => {
      if (
        !setSpeed ||
        !bytes.length ||
        bytes.length > 16 ||
        !bytes.every((b) => speeds.includes(b / 10))
      )
        return socket.destroy();
      Promise.resolve(setSpeed(bytes.at(-1) / 10)).catch(report);
    });
    send(socket, JSON.stringify(snapshot()) + "\n");
  });
  server.on("error", report);
  server.listen(file, () => {
    if (disposed) server.close();
  });
  server.unref();
  return {
    file,
    update() {
      if (!viewers.size || timer || disposed) return;
      timer = setTimeout(() => {
        timer = null;
        const frame = JSON.stringify(snapshot()) + "\n";
        for (const socket of viewers) send(socket, frame);
      }, 65);
    },
    dispose() {
      disposed = true;
      clearTimeout(timer);
      for (const socket of viewers) socket.destroy();
      if (server.listening) server.close();
    },
  };
}

// Avoid cutting an emoji in half at the start of a truncated UTF-16 string.
function tail(text) {
  if (text.length <= 12000) return text;
  return "…" + text.slice(-12000).replace(/^[\uDC00-\uDFFF]/, "");
}
class Conversation {
  messages = [];
  reset() {
    this.messages.length = 0;
  }
  add(role, text, id = randomUUID()) {
    this.messages.push({ id, role, text });
    if (this.messages.length > 40) this.messages.shift();
  }
  reply(id, text, final = false) {
    const key = "reply-" + id;
    const row = this.messages.find((m) => m.id === key);
    if (!row) this.add("Codex", text, key);
    else row.text = final ? text : row.text + text;
  }
  recent() {
    return this.messages.map(({ id, role, text }) => ({
      id,
      role,
      text: tail(text),
    }));
  }
}
module.exports = { listen, Conversation, tail, speeds };
