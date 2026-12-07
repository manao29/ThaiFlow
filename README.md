# ThaiFlow — macOS 原生流式泰语语音输入法

原生 SwiftUI / InputMethodKit 输入法，专为 macOS 打造。按住快捷键说泰语时在光标处实时流式上屏，松开按键后自动完成口语连缀词清理、免标点泰语空格分句及可选 AI 精修，Apple Silicon，macOS 13+。

## 核心能力

- **低延迟流式内联输入**：说话期间通过 `SFSpeechRecognizer (th-TH)` 与 InputMethodKit 在当前应用光标处实时 `setMarkedText` 预览。
- **原生泰语 Kedmanee 键盘与实时词汇预测**：完整兼容 macOS 原生 `com.apple.keylayout.Thai` 键位映射；打字时在光标下方展示 3 层混合联想词条（个人词频与热词 + 高频泰语口语词库与二元联想 + macOS 系统泰语词典），支持 `Tab` / `⌥1–5` / 点击快速补全。
- **双阶段 AI 精修（可选）**：
  - **LLM 文本精修**：支持豆包 / 火山方舟、DeepSeek、OpenAI、Groq 及自定义 OpenAI 兼容接口；自动去除 `เอ่อ`、`อ่า`、`แบบว่า`、`คือแบบ` 等泰语口语连缀词、纠正同音字与口语自我纠正（如 `20 22` -> `22`）。
  - **Whisper 高精度音频重识别（Groq / OpenAI）**：按住期间内存中采集 16kHz 单声道音频，松键后可由 Whisper 模型重识别并交由 LLM 精修；所有网络异常均无缝降级到本地净化文本。
- **泰语无标点空格分句**：清除误出标点，自动区分独立应答 `ครับผม` 与新句主语 `ครับ ผม...`，结合语音停顿与泰语句首话题词（如 `ปีนี้`、`วันนี้`、`ตอนนี้`）及连词补全空格。
- **隐私与安全**：音频仅在内存流转，不落盘不留历史；API 密钥加密保存在 macOS 钥匙串；拒绝网络重定向。

## 构建、测试与安装

```sh
./scripts/test.sh
./scripts/build.sh
./scripts/install.command
```

打包分发镜像（输出至 `dist/`）：

```sh
./scripts/build_dmg.sh
```

验证系统输入源状态：

```sh
~/Library/Input\ Methods/ThaiFlow.app/Contents/MacOS/ThaiFlow --diagnostics
```

## 目录结构

- `Sources/ThaiFlow/SpeechEngine.swift`：Apple Speech 流式听写与内存级 16kHz WAV 音频采集。
- `Sources/ThaiFlow/ThaiTextFormatter.swift`：泰语停顿断句、口语连缀词过滤、去标点与句法空格引擎。
- `Sources/ThaiFlow/TextCorrection.swift`：OpenAI 兼容 Chat Completions 精修、Whisper 音频转写与钥匙串管理。
- `Sources/ThaiFlow/AppModel.swift`：会话状态机、双阶段精修编排与 IMK / 辅助功能交付。
- `Sources/ThaiFlow/SystemInputMethod.swift`：InputMethodKit 服务端、单输入源维护与内联上屏。
- `Sources/ThaiFlow/Views.swift`：偏好设置窗口与毛玻璃胶囊浮窗。
