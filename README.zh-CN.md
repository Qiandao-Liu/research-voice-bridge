# Research Voice Bridge

[English](README.md) · 简体中文

**用语音和 Codex 讨论研究想法，再让它在 VS Code 项目里跑一个小测试。** 只要 Mac 在附近，戴上耳机，来回踱步或冲咖啡时也能听到结果。

![戴上耳机，边喝咖啡边和 Codex 讨论研究。](teaser/preview.gif)

> **实验版 · Apple Silicon · macOS 14+**
> 扩展在本机 VS Code 中运行。语音模式默认关闭。请在私密环境中使用，避免旁人的话被识别为指令。

## 从源码安装

需要 Apple Silicon Mac、本机 **arm64 版 VS Code 1.96+**、Xcode Command Line Tools、Node.js 22+、npm，以及有 Codex 使用权限的 ChatGPT 账户。请打开受信任的本地文件夹。暂不支持远程或虚拟工作区。多根工作区只使用第一个文件夹。

1. 在 VS Code 安装官方 Codex 扩展并用 ChatGPT 登录。Voice Bridge 会查找官方扩展自带的 Codex CLI。如果使用独立 CLI，请运行 `codex login` 选择 ChatGPT 登录，再将 `researchVoice.codexPath` 设为 `command -v codex` 输出的绝对路径。请求消耗账户额度，仅有 API key 无法使用。
2. 在终端克隆仓库并构建扩展。已有源码时，在仓库根目录执行最后一行即可。

   ```sh
   git clone https://github.com/Qiandao-Liu/research-voice-bridge.git
   cd research-voice-bridge
   bash package.sh
   ```

3. 在 VS Code 打开 **扩展 → … → 从 VSIX 安装…（Install from VSIX…）**，选择刚才目录中的 `research-voice-bridge.vsix`。如果已安装 `code` 命令，也可以在同一目录执行下面的命令。

   ```sh
   code --install-extension ./research-voice-bridge.vsix
   ```

仓库提供源码。构建脚本会编译 Swift 语音助手、进行本地临时签名（ad hoc）、运行离线测试，并通过 `npx` 获取打包工具。语音助手未经 Apple 公证，请在构建前审查源码。

## 第一次对话

1. **先用文字验证连接。** 在 VS Code 打开研究项目文件夹。按 **⇧⌘P** 打开命令面板，搜索 `Voice Bridge:` 即可找到下文的命令。运行 `Choose model and effort` 选择模型和推理强度，再用 `Send text` 提问“什么是数据泄漏？”打开 `Show transcript` 查看本轮请求的模型、推理强度和回复。这一步无需麦克风权限。
2. **设置语言和设备。** 在 VS Code **用户设置**中搜索 `researchVoice`。普通话保留默认的 `researchVoice.locale` 值 `zh-CN`，英语改为 `en-US`。在 **系统设置 → 声音** 中将输入和输出都选为 AirPods。使用其他耳机时，把 `researchVoice.device` 改为两个设备名称中共有的字样。要试用内置麦克风和扬声器，请清空这个值。
3. **开始说话。** 点击状态栏的 `Voice` 或运行 `Start listening`。允许访问麦克风和语音识别。看到 `监听中` 后说话，说完停顿约两秒。扩展自动把转写文本提交给 Codex，收到完整句子后就开始朗读。接着可以直接追问，无需按键。
4. **结束对话。** 说“结束语音模式”或运行 `Stop voice mode` 关闭麦克风并停止朗读。**正在运行和排队中的请求仍可能继续执行。** 要中断正在执行的任务，请用 `Interrupt current turn`，然后核对文字记录。

**在有训练集和测试集的项目里试一次快速检查。** 先问“为什么我们的测试准确率这么高？”再说“检查训练集和测试集里有没有相同的样本 ID，只报告重复数量，不改文件。”如果收到审批请求，请在 VS Code 中核对。实际结果取决于你自己的数据。

## 语音控制

请单独说出控制短语。其他语音会发给 Codex，例如“展开讲一下第二点”和“总结一下目前的讨论”。手动输入的文字一律发给 Codex。识别语言会影响转写效果。即使选择英语识别，部分状态和语音提示仍为中文。

| English | 中文 | 效果 |
| --- | --- | --- |
| stop speaking | 停止播报 | 本轮静音，任务继续。也可运行 `Stop speaking`。 |
| continue | 继续 | 解除静音，从头重读最近一条完整消息。 |
| repeat the conclusion | 重复刚才的结论 | 重读最近一条完整消息。 |
| experiment status | 当前实验进展如何 | 提示有待审批的请求，或报告当前阶段、耗时和排队数。也可运行 `Task status`。 |
| cancel task | 取消当前任务 | 请求中断正在执行的这一轮并清空队列。外部作业可能继续运行。 |
| increase reasoning effort | 提高推理强度 | 如果还有更高档位，下一轮提高一档。 |
| save this idea | 记下这个想法 | 将上一条完整回复保存在工作区状态中。用 `Show research notes` 查看。 |
| end voice mode | 结束语音模式 | 关闭监听和朗读。 |

## AirPods 控制（实验性）

按 **⇧⌘P** 运行 `Configure AirPods controls`，选择仅按压、仅侧倾、两者都用或关闭。确保设备名称设置**非空**，并且同时匹配输入和输出设备。启动语音模式后，可以先让 Codex 朗读一段长回复来试用。语音模式运行中也能切换控制方式。

| 手势 | 默认操作 |
| --- | --- |
| 朗读时单按任一侧耳机柄 | 暂停或从原处继续朗读。连续模式下**麦克风仍在监听**。 |
| 双按（下一首） | 停止本轮播报，Codex 继续执行任务。 |
| 三按（上一首） | 重读最近一条完整回复。 |
| 头向左侧倾，再回正 | 重读最近一条完整回复。 |
| 头向右侧倾，再回正 | 播报任务状态。 |

**按压。** 上表以 [AirPods Pro 2](https://support.apple.com/en-us/111834) 为例。macOS 提供的[媒体指令](https://developer.apple.com/documentation/mediaplayer/mpremotecommandevent)不包含左右耳标识，因此 Pro 两侧按压效果相同。如果你的 [AirPods 一代或二代设置](https://support.apple.com/en-us/108764)支持分别设置双击动作，可以把左耳设为上一首、右耳设为下一首，实现分侧控制。macOS 决定哪个播放器接收指令，键盘媒体键也可能触发同样的操作。如果按压控制了其他播放器，请先暂停它，再在听取回复时重试。

**侧倾。** 需要[支持运动传感器的耳机](https://developer.apple.com/documentation/coremotion/cmheadphonemotionmanager)并允许 macOS 访问运动数据。先保持头部正立，再让一侧耳朵向同侧肩膀倾斜约 25°，保持约四分之一秒，在 1.4 秒内回正。两次手势之间留出一秒。运动数据仅在本机处理，用后丢弃。如果手势没反应，可在 `Show transcript` 查看 AirPods 消息。走动时可能误触发。

重读和查询状态会替换排队中的朗读内容。手动录音期间忽略手势。手势不能发送请求、批准操作或取消任务。实体耳机的手势和媒体指令路由仍需实测。

## 会话与任务

- **模型。** Codex 提供可用模型和推理档位。扩展按工作区记忆选择，原选择不可用时回退到可用的默认选项。
- **历史。** 扩展会记住上次的会话。用 `New session` 新建，或用 `Resume session` 从同目录最近的至多 100 个会话中选择。切换后请重新开始监听。历史由 Codex 保存，过长的会话可能只加载一部分。扩展不会同步官方侧栏或编辑器选区。请避免两个客户端同时操作同一会话。
- **任务运行期间。** 使用名称匹配的耳机时，开口说话可以打断朗读。新问题会排在当前任务之后。任务失败或中断会清空队列。状态只反映 Codex 的活动。关闭 VS Code 后扩展会退出，正在执行的工作可能停止。

## 设置

在 **用户设置** 中搜索 `researchVoice`。修改音频设置后，请关闭并重新启动语音模式。

| 设置 | 默认值 | 用法 |
| --- | --- | --- |
| `researchVoice.locale` | `zh-CN` | 选择一种已安装、支持本机识别的语言。中英混说、公式和专名可能识别不准。 |
| `researchVoice.terms` | Codex, Python, PyTorch, gradient descent, reasoning effort | 用英文逗号分隔，添加专业术语。 |
| `researchVoice.device` | `AirPods` | 默认输入和输出设备的名称都要包含这个值。留空时，朗读期间暂停监听，无法用语音打断。 |
| `researchVoice.airPodsControls` | `off` | 可选 `presses`（按压）、`tilts`（侧倾）、`both`（两者）或 `off`（关闭）。 |
| `researchVoice.gestureActions` | 见 AirPods 表格 | 在用户设置 JSON 中把 `next`、`previous`、`tiltLeft` 或 `tiltRight` 映射为 `mute`（静音）、`repeat`（重读）、`status`（状态）或 `none`（禁用）。单按功能固定。 |
| `researchVoice.silence` | `1.8` 秒 | 可设为 0.5–15 秒。思考时停顿较长可以调高。噪声或转写内容变化可能推迟提交。 |
| `researchVoice.manual` | `false` | 开启按键说话模式。按 **⌘⌥V** 或运行 `Toggle push-to-talk` 开始录音，再操作一次提交。看到监听状态再说话，最后一个词说完稍等再提交。 |
| `researchVoice.rate` / `researchVoice.volume` | `0.5` / `1` | 调整语速（0.1–0.65）和音量（0–1）。 |
| `researchVoice.brief` | `false` | 每轮只读前两个语音片段。文字记录保留完整回复。 |
| `researchVoice.chineseVoice` / `researchVoice.englishVoice` | 系统默认 | 填写 macOS 语音 ID。构建后在仓库根目录运行 `Voice.app/Contents/MacOS/Voice --probe` 查看设备和语音。含汉字的片段使用中文语音。 |
| `researchVoice.codexPath` | 自动检测 | 指定 Codex 可执行文件路径。修改后重新加载 VS Code。 |
| `researchVoice.workspaceWrite` | `false` | 允许在沙箱内编辑工作区文件。启用前请阅读下方权限说明。 |

## 权限与隐私

- 默认沙箱为 `read-only`，审批策略为 `untrusted`。看到 `审批` 时运行 `Review pending approval`。核对命令、目录和原因，再选择 **Approve once（仅批准一次）** 或 **Decline（拒绝）**。语音无法批准操作。界面只展示 Codex 发来的命令执行和文件更改审批请求。
- 仅在可以接受文件未经逐次确认就被修改或删除的项目里启用 `researchVoice.workspaceWrite`。更改后运行 `Developer: Reload Window`。这是用户级设置，可能影响其他工作区。用完请关闭并重新加载。
- Swift 助手使用本机语音识别，不保存音频文件。转写内容会出现在本地输出中。提示词和任务上下文会按账户设置发送给 Codex。请勿口述机密信息，并检查工具权限，包括 MCP 和网络访问权限。
- 语音识别和朗读过滤都可能出错。请核实命令、结果和日志。扩展没有独立的费用上限或危险操作检测机制。请勿让高成本或破坏性任务在无人看管时运行。驾驶前请关闭语音模式。

## 常见问题

| 现象 | 排查方法 |
| --- | --- |
| 没有模型或无法连接 | 检查 ChatGPT 登录状态和 CLI 路径。重发失败请求前先查看文字记录。如果服务退出，请重启语音模式。 |
| `等待耳机` | 在 macOS 中重新连接耳机，并重新选择输入和输出设备。两者匹配后扩展会重试。蓝牙麦克风启用时音质可能降低，切换设备时声音可能短暂外放。 |
| `本地识别不可用` 或麦克风无法使用 | 检查本机已安装的语言，并在 **隐私与安全性 → 麦克风 / 语音识别** 中查看 VS Code 或 Research Voice Bridge 的权限。授权后重启 VS Code。排查期间可以用文字交流。 |
| `按键待机` | 按 **⌘⌥V** 开始录音，或关闭按键模式后重启语音模式。 |
| 会话无法恢复 | 检查项目目录，关闭其他正在使用该会话的客户端，或新建会话。 |

## 开发与测试

Swift 助手负责语音处理。扩展通过标准输入输出上的 JSON-RPC 与 Codex App Server 通信。详见[架构说明](ARCHITECTURE.md)和[人工验收清单](CHECKLIST.md)（均为中文）。

- `npm test` 运行离线检查，包含模拟多轮对话。真实耳机、断开重连、系统权限、休眠和长时间运行仍需人工验证。
- 可选的 `node smoke.js` 使用本机 Codex CLI，在临时目录发送**一次真实的订阅请求**，验证文字对话和会话恢复。不会使用麦克风。
- 欢迎提交 Issue 和 Pull Request。请附上 macOS 和 VS Code 版本、复现步骤、测试结果及脱敏日志。请移除凭据、私密对话和项目数据。

[MIT 许可证](LICENSE)
