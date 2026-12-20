# Research Voice Bridge

[English](README.md) · 简体中文

**戴上耳机，和 Codex 讨论研究想法。** Research Voice Bridge 是一款在 Mac 上运行的 VS Code 扩展。你可以边走动边讨论假设，让 Codex 在项目里做个小测试，再听它汇报结果。

Mac 负责听写和朗读。你选用的 Codex 推理模型在本地项目中执行任务，使用你的 ChatGPT 账户额度。

实验版 · Apple Silicon · macOS 14+ · [双击启动](#双击启动无需终端) · [常见问题](#常见问题)

![戴上耳机，边喝咖啡边和 Codex 讨论研究。](docs/teaser/preview.gif)

## 语音控制

**只需启动一次。** 点击 **Voice**，或按 **⌘⌥V** 或 **⌘⇧⌥V**。首次使用时完成或跳过跟读设置。看到 `Listening · Hands-free` 后开始说话。可以随时停下来想一想，**停顿多久都不会发送**。每段话会加入本地草稿。可以单独说 **“确认发送”**、**“Confirm and send”** 或 **“Send draft”**，也可以直接接在需求末尾。扩展会去掉口令，再把整份草稿发给 Codex。

**让它熟悉你的发音。** 首次在 `mixed` 模式下启动免提时，点击 **Begin**。按提示依次跟读 **Send draft**、**Discard draft**、**Pause reading**、**Resume reading** 和 **Confirm and send**，每条三遍。每说一遍，等下一个提示再继续。设置时只采集短语音片段，不转写，也不评判发音是否标准。可以跳过单条口令或整个设置。点击 **Save and continue** 开始监听。

请**单独说出**训练过的口令，扩展会将声音与跟读样本比对。声音高度匹配时，即使转写漏掉了口令，也能暂停或继续朗读。实际使用时，发送和清空草稿仍需要转写结果与口令相符或相近。接在长句末尾的口令、中文口令、Apple 识别和按键说话仍使用常规转写。更换麦克风后，可以停止语音模式，再运行 `Set up voice commands` 重新录制并替换配置。运行 `Reset voice profile` 可删除配置，下次启动混合识别免提时会再次提示跟读。

**调整朗读速度。** 在聊天窗口的倍速菜单中选择 **1×、1.5×、2×、3× 或 4×**，也可以在 VS Code 中运行 `Set reading speed`。播放中切换立即生效，所有项目共用这一设置。提示音保持原速。

**直接开口插话。** 戴着匹配的耳机时，开口会暂停朗读。可以接着说，把想法加入草稿，也可以说 **“继续朗读”** 从暂停处接着听。发送新问题会结束旧回答的朗读。说 **“结束语音模式”** 可退出并清空草稿。使用扬声器且设备设置留空时，朗读结束后才会恢复监听。

> “比较一下两个模型在验证集上的表现。”
>
> *停下来想一想。* “再检查一下训练集和验证集有没有重复样本，不要改文件，确认发送。”

句尾的“确认发送”“Confirm and send”和“Send draft”会触发提交。即使“暂停朗读”“继续朗读”等播放口令和问题被转写在同一段，扩展也会在本机处理这些口令，不把它们发给 Codex。其他控制口令请**单独说出**。键入的文字直接提交，不会带上语音草稿。

| English | 中文 | 效果 |
| --- | --- | --- |
| confirm and send | 确认发送 | 一次发送整份草稿。空草稿不会发送。 |
| send draft | 确认发送 | 另一种英文发送口令。 |
| discard draft | 清空草稿 | 丢弃尚未发送的内容。 |
| pause reading | 暂停朗读 | 暂停播报，继续监听，Codex 仍在工作。 |
| resume reading | 继续朗读 | 从暂停的位置继续，保留草稿。 |
| stop speaking | 停止播报 | 本轮静音，放弃当前朗读位置。也可运行 `Stop speaking`。 |
| repeat the conclusion | 重复刚才的结论 | 重读最近一条完整消息。 |
| experiment status | 当前实验进展如何 | 提示有待审批的请求，或报告当前阶段、耗时和排队数。也可运行 `Task status`。 |
| cancel task | 取消当前任务 | 请求中断正在执行的这一轮并清空队列。外部作业可能继续运行。 |
| increase reasoning effort | 提高推理强度 | 如果还有更高档位，下一轮提高一档。 |
| save this idea | 记下这个想法 | 将上一条完整回复保存在工作区状态中。用 `Show research notes` 查看。 |
| end voice mode | 结束语音模式 | 关闭监听和朗读。正在执行和排队的任务仍可能继续。 |

**听提示音判断进度。** 一声短音表示识别到了发送口令，正在准备文字。两声上行音表示 Codex 已接收请求。思考期间每 12 秒有一次轻提示。插话暂停时会听到两声下行音。较低的双音表示遇到问题。看到“Not sent”时，请检查草稿，再单独说“确认发送”或“Confirm and send”。个性化匹配不够确定时，单独出现的“Sand draft”或“This guy draft”等常见误识别会提示重试，不会写进草稿。排队中的请求要等到真正开始处理时才会响起接收提示。

## AirPods 控制（实验性）

手势默认关闭。**建议选仅侧倾，避免与 Apple Music 共用媒体键。** 按 **⇧⌘P** 运行 `Configure AirPods controls`，选择仅按压、仅侧倾或两者都用。以 [AirPods Pro 2](https://support.apple.com/en-us/111834) 为例，**左右耳按压效果相同**。

| 手势 | 默认操作 |
| --- | --- |
| 朗读时单按任一侧耳机柄 | 暂停或从原处继续朗读。连续模式下**麦克风仍在监听**。 |
| 双按（下一首） | 停止本轮播报，Codex 继续执行任务。 |
| 三按（上一首） | 重读最近一条完整回复。 |
| 头向左侧倾，再回正 | 暂停或从原处继续朗读。 |
| 向右侧倾并回正，**做两次** | 确认发送。等 `Draft ready` 出现后，在五秒内完成两次动作，中间保持头部正立约 1.5 秒。 |

侧倾时先保持头部正立，再向一侧肩膀倾斜约 25°，短暂停留后回正。需要耳机支持运动感应，并授权访问运动数据。走动时可能误触发。

第一次右倾后显示 `Tilt again to send`。只右倾一次、按媒体键或还在转写时侧倾都不会发送。用手势发送需要开启侧倾功能。任何手势都不能批准操作或取消任务。

## 能做什么，有哪些限制

| 使用场景 | 功能边界 |
| --- | --- |
| 用普通话或英语讨论想法、代码和实验结果 | 默认用本机 SenseVoice Small INT8 识别同一句中的中英文。请核对专业术语、专名和公式。界面和语音通知使用英文，仍可用中文提问和控制。 |
| 让 Codex 检查文件或跑一个小测试 | 工作区默认只读。部分操作需要在屏幕上审批，不能通过语音授权。 |
| 在 Codex 工作时追问 | 只有确认发送的问题才会排队。任务失败或中断会清空队列。草稿在确认前始终保留在本地。 |
| 离开键盘时查询进度 | 请保持在 Mac 的音频连接范围内，并让 VS Code 保持运行。状态只反映当前 Codex 任务，外部作业可能独立运行。 |
| 在同一会话中切换语音和文字 | 仅支持受信任的本地文件夹。多根工作区使用第一个文件夹。不支持远程或虚拟工作区，也不会实时同步官方侧栏或自动获取编辑器选区。 |

**隐私。** 监听默认关闭。旁人的声音可能进入草稿或触发口令，请在私密环境中使用。音频仅在本机处理，未发送的内容只保存在内存中，退出语音模式后会清除。已提交的提示词和任务上下文会发给 Codex。

## 双击启动，无需终端

1. 安装 Apple Silicon 版 VS Code 和官方 Codex 扩展，用 ChatGPT 登录。
2. 在 Finder 里双击可信克隆目录中的 **Start Voice Bridge.app**。窗口内的 **User Guide** 提供快速上手、语音口令和 AirPods 手势图解。选 **New Project（新建工作区）** 在 ~/Research Voice Bridge 下创建新文件夹，或选 **Open Project…（已有工作区）** 打开已有文件夹或 .code-workspace 文件。请保留启动器在仓库中的位置。首次运行或升级时自动组装并安装扩展，无需 Node、Python 或开发工具。
3. 在 VS Code 中只信任你认识的文件夹。点击 **Voice** 或按 **⇧⌥⌘V**（`Toggle voice mode`）开始监听，并授予麦克风权限。启动器不会自动开麦。按 **⇧⌥⌘W**（`Open workspace`）可另开项目。升级后如窗口已打开，请重新加载。

**实时对话窗口。** 启动器会和 VS Code 一起保持打开，点击图钉可置顶。每次停顿后可看到本地草稿，窗口还会显示待发送内容、最近 40 条消息和逐步生成的 Codex 回答。长消息显示末尾 12,000 个字符，完整对话可在 VS Code 中运行 `Show transcript` 查看。点击 **Projects & Guide** 可回到指南和项目选择窗口。关闭对话窗口不会停止监听，请说“结束语音模式”关闭语音。

对话窗口通过用户私有目录下的本地 Unix 套接字连接选定项目。窗口只能调整朗读速度，不能提交问题或批准操作。同一 macOS 账户下的其他进程也可以访问，启动器不会创建聊天记录文件。

**工作区自动命名。** 在 Finder 选 **New Project**，或在 `Open workspace` 中选 **New research folder**。语音或文字对话成功完成两轮后，扩展会分别截取两次提问的前 600 个字符，通过一次额外的临时 Codex 请求生成名称，会消耗额度。语音控制、取消及失败的轮次不计入。名称最多包含三个小写英文单词，以下划线连接，例如 `retrieval_quality_test`。

当前窗口会显示新名称，已有自定义工作区标题时会保留。以后打开 `~/Research Voice Bridge/retrieval_quality_test.code-workspace` 即可按主题找到项目并继续对话。项目文件保留在 `~/Research Voice Bridge/Projects/` 下，路径不变。不会覆盖已有项目或工作区文件。如果命名失败，可以查看转写日志，重新打开项目并成功完成下一轮对话后重试。

启动器经过本地签名，未经 Apple 公证。如 macOS 阻止运行，请审查源码后按下文构建。仓库已包含[模型与许可](assets/models/README.md)。语音识别离线运行，Codex 仍需要联网。

## 从源码构建（可选）

需要 Apple Silicon Mac、本机 **arm64 版 VS Code 1.96+**、Xcode Command Line Tools、Node.js 22+、npm，以及有 Codex 使用权限的 ChatGPT 账户。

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

构建脚本会编译 Swift 语音助手、进行本地临时签名（ad hoc）、运行离线测试，并通过 `npx` 获取打包工具。语音助手未经 Apple 公证，请在构建前审查源码。

## 第一次对话

1. **先用文字验证连接。** 在 VS Code 打开受信任的本地研究项目文件夹。按 **⇧⌘P** 打开命令面板，搜索 `Voice Bridge:` 即可找到下文的命令。运行 `Choose model and effort` 选择模型和推理强度，再用 `Send text` 提问“什么是数据泄漏？”打开 `Show transcript` 查看本轮请求的模型、推理强度和回复。这一步无需麦克风权限。
2. **设置语言和设备。** 在 VS Code **用户设置**中搜索 `researchVoice`。中英混说保留默认的 `mixed`。使用 Apple 识别时将 `researchVoice.locale` 设为普通话 `zh-CN` 或英语 `en-US`。在 **系统设置 → 声音** 中将输入和输出都选为 AirPods。使用其他耳机时，把 `researchVoice.device` 改为两个设备名称中共有的字样。要试用内置麦克风和扬声器，请清空这个值。
3. **开始说话。** 点击 `Voice` 或运行 `Start listening`。允许访问麦克风，只有 Apple 模式需要语音识别权限。说完需求后直接接一句“确认发送”。Codex 会朗读回答。使用匹配的耳机时，麦克风会保持监听，随时可以追问。
4. **结束对话。** 说“结束语音模式”或运行 `Stop voice mode` 关闭麦克风并停止朗读。**正在运行和排队中的请求仍可能继续执行。** 要中断正在执行的任务，请用 `Interrupt current turn`，然后核对文字记录。

### 模型和会话历史

每次新建或恢复对话时，扩展都会自动提示 Codex 用适合朗读的自然语言输出文字，用口语解释符号，避免图片、字符画、图示和表格。这段指令不会额外生成一轮对话。模型的实际回复可能仍有差异。

Codex 提供可用的模型和推理档位。扩展按工作区记忆选择，原选择不可用时回退到可用的默认选项。

扩展会记住上次的会话。用 `New session` 新建，或用 `Resume session` 从同目录最近的至多 100 个会话中选择。切换后请重新开始监听。历史由 Codex 保存，过长的会话可能只加载一部分。请避免两个客户端同时操作同一会话。

## 设置

在 **用户设置** 中搜索 `researchVoice`。除实时倍速外，修改其他音频设置后请重启语音模式。

| 设置 | 默认值 | 用法 |
| --- | --- | --- |
| `researchVoice.recognizer` | `mixed` | SenseVoice 中英混说。可切换到 `apple` 使用系统识别，修改后重启语音模式。 |
| `researchVoice.locale` | `zh-CN` | 仅 Apple 模式。选择一种已安装、支持本机识别的语言。中英混说、公式和专名可能识别不准。 |
| `researchVoice.terms` | Codex, Python, PyTorch, gradient descent, reasoning effort | 仅 Apple 模式。用英文逗号分隔，添加专业术语。 |
| `researchVoice.device` | `AirPods` | 默认输入和输出设备的名称都要包含这个值。留空时，朗读期间暂停监听，无法用语音打断。 |
| `researchVoice.airPodsControls` | `off` | 可选 `presses`（按压）、`tilts`（侧倾）、`both`（两者）或 `off`（关闭）。 |
| `researchVoice.gestureActions` | 见 AirPods 表格 | 将 `next`、`previous`、`tiltLeft` 或 `tiltRight` 映射为 `togglePlayback`（暂停或继续）、`mute`（静音）、`repeat`（重读）、`status`（状态）或 `none`（禁用）。仅侧倾可选 `confirmSend`（连续两次同向动作）。单按功能固定。 |
| `researchVoice.soundCues` | `true` | 语音模式下播放状态提示音。修改后重启语音模式生效。 |
| `researchVoice.silence` | `0.8` 秒 | 只用于区分草稿片段和口令（0.5–15 秒）。停顿不会触发发送。修改后重启语音模式生效。 |
| `researchVoice.manual` | `false` | 可选的按键说话模式。开启后用 **⌘⌥V** 或 `Toggle push-to-talk` 开始录音，再按一次发送。修改设置会停止当前录音。 |
| `researchVoice.speed` | `1` | 实时朗读倍速（1、1.5、2、3 或 4）。 |
| `researchVoice.rate` / `researchVoice.volume` | `0.5` / `1` | 调整基础语速（0.1–0.65）和音量（0–1）。 |
| `researchVoice.brief` | `false` | 每轮只读前两个语音片段。文字记录保留完整回复。 |
| `researchVoice.chineseVoice` / `researchVoice.englishVoice` | 系统默认 | 填写 macOS 语音 ID。构建后在仓库根目录运行 `Voice.app/Contents/MacOS/Voice --probe` 查看设备和语音。含汉字的片段使用中文语音。 |
| `researchVoice.codexPath` | 自动检测 | 指定 Codex 可执行文件路径。修改后重新加载 VS Code。 |
| `researchVoice.autoNameWorkspace` | `true` | 自动命名 Voice Bridge 新建的项目。开始对话前关闭即可跳过额外的 Codex 请求，保留初始文件夹编号。 |
| `researchVoice.workspaceWrite` | `false` | 允许在沙箱内编辑工作区文件。启用前请阅读下方权限说明。 |

### AirPods 设置

- **设备匹配。** 设备名设置不能为空，且要同时匹配音频输入和输出。可以在语音模式中切换控制方式，建议先用一段长回复试用。重读和查询状态会替换排队中的朗读内容。手动录音期间忽略手势。
- **按压。** macOS 提供的[媒体指令](https://developer.apple.com/documentation/mediaplayer/mpremotecommandevent)不包含左右耳标识。如果你的 [AirPods 一代或二代设置](https://support.apple.com/en-us/108764)支持分别设置双击动作，可以把左耳设为上一首、右耳设为下一首，实现分侧控制。
- **侧倾。** 使用[支持运动传感器的耳机](https://developer.apple.com/documentation/coremotion/cmheadphonemotionmanager)时，侧倾保持约四分之一秒，在 1.4 秒内回正。两次手势之间留出一秒。运动数据仅在本机处理，用后丢弃。

## 权限与隐私

- 默认沙箱为 `read-only`，审批策略为 `untrusted`。看到 `Approval required` 时，点击聊天窗口的 **Show VS Code**，再点击 VS Code 状态栏的审批提示，或运行 `Review pending approval`。排队中的问题要等当前任务结束后才会处理。核对命令、目录和原因，再选择 **Approve once（仅批准一次）** 或 **Decline（拒绝）**。语音无法批准操作。界面只展示 Codex 发来的命令执行和文件更改审批请求。
- 仅在可以接受文件未经逐次确认就被修改或删除的项目里启用 `researchVoice.workspaceWrite`。更改后运行 `Developer: Reload Window`。这是用户级设置，可能影响其他工作区。用完请关闭并重新加载。
- 跟读内容不会进入草稿或发给 Codex。扩展只在 VS Code 的本机扩展存储中保存声音特征，供这台 Mac 的各个项目共用，不保存录音。匹配可能出错，也不能验证说话人的身份。
- 转写内容会出现在本地输出中。请勿口述机密信息，并检查工具权限，包括 MCP 和网络访问权限。
- 语音识别和朗读过滤都可能出错。请核实命令、结果和日志。扩展没有独立的费用上限或危险操作检测机制。请勿让高成本或破坏性任务在无人看管时运行。驾驶前请关闭语音模式。

## 常见问题

| 现象 | 排查方法 |
| --- | --- |
| 没有模型或无法连接 | 检查 ChatGPT 登录状态和 CLI 路径。重发失败请求前先查看文字记录。如果服务退出，请重启语音模式。 |
| `Waiting for AirPods` | 在 macOS 中重新连接耳机，并重新选择输入和输出设备。两者匹配后扩展会重试。蓝牙麦克风启用时音质可能降低，切换设备时声音可能短暂外放。 |
| `On-device recognition unavailable` 或麦克风无法使用 | 检查本机已安装的语言，并在 **隐私与安全性 → 麦克风 / 语音识别** 中查看 VS Code 或 Research Voice Bridge 的权限。授权后重启 VS Code。排查期间可以用文字交流。 |
| 对话窗口一直显示 `Waiting for VS Code` | 确认所选项目已打开并受信任。升级后在 VS Code 运行 `Developer: Reload Window`。 |
| 显示 `Draft ready` 但没有回答 | 单独说“确认发送”，或开启侧倾后向右倾两次。说“清空草稿”可以重新开始。 |
| `Push-to-talk ready` 或 `Recording · ⌘⌥V to send` | 在用户设置中关闭 `researchVoice.manual`，再点 **Voice**，即可用语音口令确认发送。 |
| 会话无法恢复 | 检查项目目录，关闭其他正在使用该会话的客户端，或新建会话。 |
| 按压控制了其他播放器 | 仅朗读或暂停朗读时申请媒体键，音乐 App 打开时让出。实体按压仍可能由 macOS 启动音乐，请改用侧倾或语音。 |
| 侧倾没反应 | 检查运动权限，并在 `Show transcript` 查看 AirPods 消息。 |

## 开发与测试

Swift 助手负责语音处理。运行 `bash src/launcher/build.sh` 重新构建 Finder 启动器。扩展通过标准输入输出上的 JSON-RPC 与 Codex App Server 通信。详见[架构说明](docs/ARCHITECTURE.md)和[人工验收清单](docs/CHECKLIST.md)（均为英文）。

- `npm test` 运行离线检查，包含十轮模拟对话。打包后运行 `bash tests/conversation/run.sh`，可用带背景声的中英文合成语音测试本地草稿分段，需要 ffmpeg 和 macOS 系统语音。实体手势、媒体路由、重连、权限、睡眠和长时间运行仍需手动测试。
- 可选的 `node tests/smoke.js` 使用本机 Codex CLI，在临时目录发送**一次真实的订阅请求**，验证文字对话和会话恢复。不会使用麦克风。
- 欢迎提交 Issue 和 Pull Request。请附上 macOS 和 VS Code 版本、复现步骤、测试结果及脱敏日志。请移除凭据、私密对话和项目数据。

[MIT 许可证](LICENSE)
