# 设计决策与调查

2026-12-19，本机 VS Code 1.147、openai.chatgpt 26.1215.41732、Codex CLI 0.179.0-alpha.5.1。[IDE 命令](https://developers.openai.com/codex/ide/commands)和本机 manifest 有打开面板、添加上下文等入口，未找到公开的活跃线程双向流接口。openai.codex-audio 的 api 为 none。[Audio for Codex](https://marketplace.visualstudio.com/items?itemName=SpeakingPromptly.audio-for-codex) 通过 hook 和会话记录提供朗读，不直接承担双工控制，不复用私有接口或读取会话文件。

[SDK](https://developers.openai.com/codex/sdk) 支持恢复线程。选择 [App Server](https://developers.openai.com/codex/app-server) 的 stdio JSON-RPC，直接获取 model/list、account/read、thread/list、thread/resume、审批和 turn 事件。用本机 codex app-server generate-json-schema 校对。实际账户返回 chatgpt，模型包括 gpt-6.3-astra 和 gpt-6.2-sol，均报告 high 和 xhigh。列表不保证剩余额度或请求成功。

[Apple Speech](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportsondevicerecognition) 能力受已安装语言和系统影响，必须支持本地处理。先采用单主语言加术语提示，免下载权重。[whisper.cpp](https://github.com/ggml-org/whisper.cpp) 可利用 Metal，多语模型值得后续比较，但增加模型分发和推理开销。AVSpeechSynthesizer 可直接排队和中断，用系统中英文声音，无需 Kokoro 运行时。

VS Code 本地扩展管理线程、权限、状态和文本。Swift 子进程独占本地音频，按行交换 JSON，不发送音频给 Codex。只发送识别文本及任务上下文。两条独立状态线分别跟踪推理和语音。中断播报不改变 turn，忙时新请求排队。审批留在屏幕上。

## 耳机控制

语音模式下，Swift 助手只在非空设备名称同时匹配默认输入输出时注册用户选择的控制。切换设备或控制模式时解绑。通过 MPRemoteCommandCenter 接收播放、暂停和切歌指令，MPNowPlayingInfoCenter 只显示固定应用名和播放状态。播放暂停在助手内处理，不改变麦克风状态。媒体指令没有左右耳来源信息，其他设备的媒体键也可能触发。

侧倾模式用 CMHeadphoneMotionManager 的重力向量识别正立、侧倾停留和回正序列。只向扩展发送动作名称，传感器样本不落盘。扩展对切歌和侧倾指令使用本地动作白名单，不走语音转写、模型输入、任务中断或审批路径。

## 本地混合识别与启动器（0.3）

默认使用仓库提供的 SenseVoiceSmall INT8，Apple Speech 单语言模式仍可选。Swift 从输入缓冲区取单声道 Float32，保留短暂前导音频，按音量和停顿划分语句。串行后台队列通过 sherpa-onnx 直接处理内存样本，输入采样率由运行时转换。连续长句每 22 秒分段解码，最终停顿或按键提交后才发送合并结果。音频设备切换会丢弃未完成的转写。嘈杂环境和跨段单词可能影响结果。模型和运行时来源见 [models](models/README.md)。

Finder 启动器使用 VS Code 自带的命令行工具，直接传递路径参数。首次安装或升级时，验证本地分卷的 SHA-256，提取模型和词表，加入扩展模板并安装。无需把工作区设为可信或自动请求麦克风权限。控制器只在朗读和暂停期间申请可选媒体键，音乐应用运行时释放媒体键。系统仍可自行响应耳机按压。
