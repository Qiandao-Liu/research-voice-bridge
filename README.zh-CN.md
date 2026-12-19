# Research Voice Bridge 0.1
[English](README.md) | 中文

Research Voice Bridge 是一个实验性的 VS Code 语音扩展：在本地研究工作区与 Codex 对话，用语音提问、收听回答，并通过文字记录核对内容。

它适合边思考边讨论代码或实验、回顾长对话的结论，以及不方便持续打字时进行头脑风暴。支持中文和英文控制短语；识别可能出错，重要结果和操作仍需人工核实。

源码仓库不包含生成的 app 或 VSIX。安装前请准备 Xcode Command Line Tools、Node.js 22+ 和 npm，在项目目录运行 `bash package.sh` 生成 VSIX；脚本会通过 npx 获取 `@vscode/vsce`。仅从可信源码构建。许可证为 [MIT](LICENSE)。

`npm test` 运行离线单元测试；麦克风、蓝牙、权限及真实 Codex 端到端场景仍需人工验证。


Apple Silicon、macOS 14+、本机 arm64 VS Code 1.96+。实验版。使用第一个工作区文件夹。只在私密、受信任的环境开启连续监听，旁人的话也可能被执行。默认不开麦。

## 安装与首次使用

1. 在 VS Code 扩展视图的 … 菜单选择 Install from VSIX，选择 research-voice-bridge.vsix。也可在项目目录执行下方命令。此包为本机 ad hoc 签名，未公证。如系统阻止运行，请从已审查源码本地构建。
2. 安装官方 Codex 扩展并使用 ChatGPT 登录。扩展优先寻找官方扩展所带的 macOS arm64 CLI，也可用用户设置 researchVoice.codexPath 指向独立 CLI，运行 codex login。仅接受 account/read 返回 chatgpt，消耗该账户额度。无需 API key。
3. 打开受信任的本地文件夹。按 ⇧⌘P 搜索 Voice Bridge，选 Choose model and effort，然后 Send text 试问一句。Show transcript 打开输出面板。模型列表来自本机服务，按工作区记忆选择，失效时回退服务默认值。每轮在输出面板记录请求的模型和档位。
4. 系统设置 → 声音中将输入和输出均选为 AirPods。在听写设置中安装对应语言。点击状态栏 Voice 或运行 Start listening，按提示允许麦克风及语音识别。若拒绝过，在隐私与安全性里检查 VS Code 或 Research Voice Bridge 的授权并重启。等待“监听中”再讲话。
5. 说“请简要解释什么是统计功效”，停顿约两秒。再说“展开讲一下第二点”或“总结一下目前的讨论”。说“结束语音模式”或执行 Stop voice mode 关闭麦克风。退出语音不会中断当前任务，已提交和已排队的请求仍可运行。关闭 VS Code 会终止扩展进程，不保证实验继续。

```sh
code --install-extension ./research-voice-bridge.vsix
```

## 交互与配置

|中文|English|行为|
|---|---|---|
|停止播报|stop speaking|清空朗读并静音本轮，不取消任务|
|继续|continue|重读最近完整消息，恢复本轮播报|
|重复刚才的结论|repeat the conclusion|重读最近完整消息|
|当前实验进展如何|experiment status|报告本地阶段、耗时和排队数|
|取消当前任务|cancel task|请求中断当前轮，清空后续队列，不能确保外部作业停止|
|提高推理强度|increase reasoning effort|按服务返回顺序提高一档，下一轮生效|
|把这个 idea 记录下来|save this idea|将上次完整回复存至工作区状态，Show research notes 查看|
|结束语音模式|end voice mode|停止音频|

其他语句直接交给 Codex，包括 “Explain point two” 和 “Summarize our discussion”。一次只运行一轮。新问题可打断耳机朗读，运行中的任务结束后才会处理新问题。失败或中断时丢弃后续队列。Send text 绕过语音命令解析。New session 新建，Resume session 从最近 100 条同目录候选中选取，切换后需重新开启语音。历史由 Codex 存储，输出面板显示本次连接的消息和恢复接口返回的历史，长线程可能只返回部分记录。不要同时从两个客户端操作同一线程。不会自动获得编辑器选区或同步正在打开的官方侧栏。

在 VS Code 用户设置搜索 researchVoice。音频设置在下次启动语音时读取。

- locale 默认 zh-CN，可选 en-US。terms 用逗号添加术语。仅使用本地识别，单语言识别器对混说、专名与公式可能误识别。silence 默认 1.8 秒，音量和转写变化均可延迟提交。噪声可能导致迟迟不提交。
- manual 开启后用 ⌘⌥V 切换录音，再按提交，等待“监听中”才开始讲话，最后一个词显示在识别结果前过早提交可能被截断。
- device 默认 AirPods，可改为两个设备名共有的耳机名称。留空允许系统默认设备，朗读期间暂停监听，无法语音打断。蓝牙双向模式可能降低音质。每 200 毫秒检查默认设备，切换时可能短暂外放。系统重新连接并选回耳机后恢复，不能强制配对。
- rate、volume、brief 控制语速、音量及每轮只读前两句。chineseVoice、englishVoice 填系统语音 ID，在源码目录运行 Voice.app/Contents/MacOS/Voice --probe 查看。按句选声音，混排句含汉字时用中文。
- workspaceWrite 默认关闭。仅在隔离项目需要自动编辑时开启，执行 Developer: Reload Window 后生效。打开后工作区内的修改和删除可能不弹窗。

## 安全边界

默认 read-only、untrusted 及人工审批。出现审批时用 Review pending approval 核对命令、目录和原因，仅可批准一次或拒绝。其他不支持的服务器请求返回错误。语音不能批准。只有服务器实际发来的审批能排队。此版本没有独立成本计量、危险意图判定或逐命令白名单，提示词无法提供强制保障。检查 Codex 的可信规则、MCP、联网工具和项目配置，在无敏感数据和云凭据的独立目录测试。勿用于无人看管的高成本、破坏性或涉密任务。驾驶时请停用。

不写音频文件。识别文本会进入本地输出和 Codex，对话及工具上下文按账户设置处理。研究笔记保存在 VS Code 工作区状态。断网时显示服务错误或重试状态，失败后检查记录再决定是否重发。服务进程退出需重新启动语音。恢复失败时用 New session。

## 构建和验证

安装 Xcode Command Line Tools、Node 22+ 和 npm。运行 bash package.sh 构建 Swift、测试并通过 vsce 打包。npm test 无需网络。node smoke.js 使用 PATH 中的 codex 和真实订阅，在临时文件夹提交一轮极短请求并重新连接恢复。设计和调查见 ARCHITECTURE.md，人工验收见 CHECKLIST.md。
