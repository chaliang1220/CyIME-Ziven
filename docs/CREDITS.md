# 鸣谢

CyIME-Ziven 基于 [Cyletix/CyIME](https://github.com/Cyletix/CyIME)，沿用其全部上游依赖与致谢；本页同时列出本 fork 新增的 macOS / Rust 部分所用组件。

许可证全文和版权声明见 `app/src/main/assets/NOTICE.txt`、`app/src/main/assets/licenses/` 和各方案目录下的 NOTICE 文件；应用里在「设置 › 关于 › 鸣谢」和「开源许可证」。完整列表（含作者、用途和许可证）如下。

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [CyIME](https://github.com/Cyletix/CyIME) | Cyletix | 本 fork 的上游 | GPL-3.0 |
| [Xime](https://github.com/ximeiorg/Xime) | Kingz Cheung | CyIME 基于 Xime 2.8.5 版本开发 | GPL-3.0 |

核心依赖：[librime](https://github.com/rime/librime)、[雾凇拼音](https://github.com/iDvel/rime-ice)、[sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)、[SenseVoice](https://github.com/FunAudioLLM/SenseVoice)、[Paraformer](https://github.com/modelscope/FunASR)、[ochwpro](https://www.modelscope.cn/models/bikeand/ochwpro)、[PaddleOCR](https://github.com/PaddlePaddle/PaddleOCR)、[ONNX Runtime](https://github.com/microsoft/onnxruntime)、[LCCC](https://github.com/thu-coai/CDial-GPT)。

## 本 fork 新增（macOS / 共享层）

### 平台与系统框架

| 组件 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [Swift](https://www.swift.org)、[SwiftUI](https://developer.apple.com/swiftui/) | Apple | macOS 客户端开发语言与界面 | Apache-2.0 |
| [InputMethodKit](https://developer.apple.com/documentation/inputmethodkit) | Apple | macOS 输入法服务（IMKServer / IMKInputController） | 系统框架 |
| [Network](https://developer.apple.com/documentation/network) | Apple | 局域网剪贴板同步的 HTTP 服务端 | 系统框架 |
| [Vision](https://developer.apple.com/documentation/vision) | Apple | 截屏离线识字（OCR） | 系统框架 |
| [Speech](https://developer.apple.com/documentation/speech)、[AVFoundation](https://developer.apple.com/av-foundation) | Apple | 离线语音输入与实时字幕 | 系统框架 |

### Rust 共享核心（shared/core）

| 组件 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [serde](https://github.com/serde-rs/serde)、[serde_json](https://github.com/serde-rs/json) | Erick Tryzelaar、David Tolnay 及贡献者 | 备份 / 剪贴板协议 JSON 编解码 | MIT 或 Apache-2.0 |
| [sha2](https://github.com/RustCrypto/hashes) | RustCrypto | 剪贴板内容 SHA-256 校验 | MIT 或 Apache-2.0 |
| [base64](https://github.com/marshallpierce/rust-base64) | Marshall Pierce 及贡献者 | HTTP Basic 鉴权编解码 | MIT 或 Apache-2.0 |
| [getrandom](https://github.com/rust-random/getrandom) | Rust 随机数工作组 | 配对码随机源 | MIT 或 Apache-2.0 |

## 上游完整清单

### 输入引擎

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [librime](https://github.com/rime/librime)（经 [ximeiorg/librime](https://github.com/ximeiorg/librime)） | 佛振（lotem）及 Rime 社区 | 输入引擎 | BSD-3-Clause |
| [librime-lua](https://github.com/hchunhui/librime-lua) | hchunhui | 方案里的 Lua 脚本 | BSD-3-Clause |
| [librime-octagram](https://github.com/lotem/librime-octagram) | 佛振（lotem） | 九键语法模型 | GPL-3.0 |
| [librime-predict](https://github.com/rime/librime-predict) | Rime | 联想 | BSD-3-Clause |
| [OpenCC](https://github.com/BYVoid/OpenCC) | BYVoid（Carbo Kuo） | 简繁转换 | Apache-2.0 |
| [Boost](https://www.boost.org) | Boost 社区 | librime 依赖 | BSL-1.0 |
| [glog](https://github.com/google/glog) | Google | librime 依赖 | BSD-3-Clause |
| [yaml-cpp](https://github.com/jbeder/yaml-cpp) | Jesse Beder | librime 依赖 | MIT |
| [LevelDB](https://github.com/google/leveldb) | Google | librime 依赖 | BSD-3-Clause |
| [marisa-trie](https://github.com/s-yata/marisa-trie) | Susumu Yata | librime 依赖 | BSD-2-Clause 或 LGPL-2.1 |
| [Snappy](https://github.com/google/snappy) | Google | librime 依赖 | BSD-3-Clause |

### 词库与方案

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [雾凇拼音](https://github.com/iDvel/rime-ice) | iDvel（Dvel） | 全拼、小鹤双拼、九键、14 键的词库和方案 | GPL-3.0 |
| [万象语言模型](https://github.com/amzxyz/RIME-LMDG) | amzxyz | 九键语法增强（可下载） | CC BY 4.0 |
| [rime-wubi](https://github.com/kingzcheung/rime-wubi)（fork 自 [rime-wubi86-jidian](https://github.com/KyleBing/rime-wubi86-jidian)） | kingzcheung；KyleBing | 五笔 86 方案、手写的五笔反查 | Apache-2.0 |
| [rime-wubi98](https://github.com/cz-archive/rime-wubi98) | cz-archive | 五笔 98（可下载） | GPL-3.0 |
| [ChaiPUA 字体](https://github.com/tansongchen/input) | 谭淞宸（tansongchen） | 显示五笔字根等扩展区字符 | 未标明 |
| [遍黑体 Plangothic](https://github.com/Fitzgerald-Porthmouth-Koenigsegg/Plangothic-Project) | Plangothic Project | 补字字体（改名 CyIME Han Ext）：手机字体没有的扩展区字（𰻝 biang 等）在候选里正常显示 | SIL OFL 1.1 |
| [rime-stroke](https://github.com/rime/rime-stroke) | 四季的風、雪齋、Kunki Chou、宋天 | 笔画方案 | LGPL-3.0 |
| [Cangjie5](https://github.com/Jackchows/Cangjie5) | Jackchows；倉頡之友·馬來西亞 | 仓颉五代码表 | MIT |
| [rime-cangjie](https://github.com/rime/rime-cangjie)、[rime-bopomofo](https://github.com/rime/rime-bopomofo) | Rime | 仓颉、注音方案的写法参照 | LGPL-3.0 |
| [小麦注音](https://github.com/openvanilla/McBopomofo) | OpenVanilla | 台湾词、读音和词频 | MIT |
| [rime-jaroomaji](https://github.com/lazyfoxchan/rime-jaroomaji) | lazy fox chan | 日语方案和词库 | Apache-2.0（词库另附 Mozc、JMdict 许可） |
| [FrequencyWords](https://github.com/hermitdave/FrequencyWords) | Hermit Dave | 西班牙语补全词表 | MIT；词表 CC BY-SA 4.0 |
| [搜狗细胞词库](https://pinyin.sogou.com/dict/) | 搜狗及词库作者 | 分类词库（应用内从搜狗下载） | 版权归原作者 |

### 候选释义

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [ECDICT](https://github.com/skywind3000/ECDICT) | skywind3000（Linwei） | 英→中释义 | MIT |
| [CC-CEDICT](https://www.mdbg.net/chinese/dictionary?page=cc-cedict) | MDBG | 中→英释义 | CC BY-SA 4.0 |
| [opus-mt-zh-en](https://huggingface.co/Helsinki-NLP/opus-mt-zh-en) | Helsinki-NLP | 常见短语的参考译文（电脑上离线生成） | CC BY 4.0 |

### 语料（训练 CyIME 自己的模型）

| 语料 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [LCCC](https://github.com/thu-coai/CDial-GPT) | 清华大学 CoAI 小组 | 整句模型、联想底表、26 键词频 | MIT |
| [OpenSubtitles](https://opus.nlpl.eu/OpenSubtitles/corpus/version/OpenSubtitles) | opensubtitles.org；OPUS | 整句模型、联想底表的口语部分 | 未标明 |
| [Tatoeba](https://tatoeba.org/) | Tatoeba 贡献者 | 英文滑行和下一词的词频、词对（只存统计） | CC BY 2.0 FR |
| [Taskmaster-1](https://github.com/google-research-datasets/Taskmaster) | Google | 英文滑行和下一词的口语词对（只存统计） | CC BY 4.0 |
| [MathWriting](https://github.com/google-research/google-research/tree/master/mathwriting) | Google | 公式手写模型 | CC BY-NC-SA 4.0 |

### 语音

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) | k2-fsa（新一代 Kaldi） | 语音识别、断句、声纹运行库和模型导出 | Apache-2.0 |
| [Silero VAD](https://github.com/snakers4/silero-vad) | Silero | 语音断句 | MIT |
| [SenseVoice](https://github.com/FunAudioLLM/SenseVoice) | 阿里巴巴 FunAudioLLM | 多语言识别、整句定稿 | FunASR 模型许可（需署名） |
| [Paraformer](https://github.com/modelscope/FunASR) | 阿里巴巴达摩院 FunASR | 中英流式识别 | Apache-2.0 |
| [Zipformer 中文](https://github.com/k2-fsa/sherpa-onnx) | k2-fsa | 中文流式识别 | Apache-2.0 |
| [X-ASR zh-en](https://huggingface.co/GilgameshWind/X-ASR-zh-en) | GilgameshWind | 中文整句定稿（可下载） | Apache-2.0 |
| [ReazonSpeech k2 v2](https://huggingface.co/reazon-research/reazonspeech-k2-v2) | Reazon Research | 日语识别 | Apache-2.0 |
| [3D-Speaker CAM++](https://github.com/modelscope/3D-Speaker) | 阿里巴巴 3D-Speaker | 字幕区分说话人 | Apache-2.0 |

### 手写与识字

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [ochwpro](https://www.modelscope.cn/models/bikeand/ochwpro) | bikeand | 中文手写识别 | MIT |
| [Make Me a Hanzi](https://github.com/skishore/makemeahanzi) | Shaunak Kishore | 生僻字模板的笔顺、部件（电脑上离线生成） | Arphic；字典 LGPL-3.0 |
| [AnimCJK](https://github.com/parsimonhi/animCJK) | parsimonhi | 生僻字模板的笔顺（电脑上离线生成） | Arphic |
| [cjkvi-ids](https://github.com/cjkvi/cjkvi-ids) | CJKVI（数据源自 CHISE） | 生僻字按部件拼笔顺（电脑上离线生成） | GPL-2.0 |
| [KaTeX](https://github.com/KaTeX/KaTeX) | KaTeX 作者 | 显示手写公式 | MIT |
| [PaddleOCR PP-OCRv5](https://github.com/PaddlePaddle/PaddleOCR) | PaddlePaddle | 拍照识字模型 | Apache-2.0 |
| [RapidOCR](https://github.com/RapidAI/RapidOCR) | RapidAI | 识字模型的 ONNX 版本 | Apache-2.0 |
| [OpenCV](https://github.com/opencv/opencv) | OpenCV | 拍照识字的图像处理 | Apache-2.0 |

### 翻译与推理

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [ONNX Runtime](https://github.com/microsoft/onnxruntime) | Microsoft | 手写、联想、识字等模型推理 | MIT |
| [slimt](https://github.com/jerinphilip/slimt) | Jerin Philip；David Ventura | 离线翻译引擎 | GPL-2.0 |
| [Firefox 翻译模型](https://github.com/mozilla/translations) | Mozilla | 中英、英日离线翻译，中日互译在本机经英语中转（可下载） | MPL-2.0 |
| [UER-py](https://github.com/dbiir/UER-py) 中文 RoBERTa | UER 团队 | 九键整句打分（已停用，词表仍在包里） | Apache-2.0 |

### Android 库

| 项目 | 作者 | 用途 | 许可证 |
| --- | --- | --- | --- |
| [Kotlin](https://kotlinlang.org)、[kotlinx.serialization](https://github.com/Kotlin/kotlinx.serialization) | JetBrains | 开发语言、数据读写 | Apache-2.0 |
| [Jetpack Compose 与 AndroidX](https://developer.android.com/jetpack/androidx)（含 CameraX、Room） | Google | 界面、相机、数据库 | Apache-2.0 |
| [Material Components](https://github.com/material-components/material-components-android) | Google | 界面控件 | Apache-2.0 |
| [OkHttp](https://github.com/square/okhttp) | Square | 下载 | Apache-2.0 |
| [Coil](https://github.com/coil-kt/coil) | Coil 作者 | 图片加载 | Apache-2.0 |
| [kaml](https://github.com/charleskorn/kaml) | Charles Korn | 读写 YAML | Apache-2.0 |
| [ZXing](https://github.com/zxing/zxing) | ZXing 作者 | 配对二维码 | Apache-2.0 |
| [exp4j](https://github.com/fasseg/exp4j) | Frank Asseg | 计算器 | Apache-2.0 |
| [Apache Commons Compress](https://commons.apache.org/proper/commons-compress/) | Apache 软件基金会 | 解压 | Apache-2.0 |
| [LuaJ](https://github.com/luaj/luaj) | LuaJ 作者 | 插件运行时 | MIT |
| [sora-editor](https://github.com/Rosemoe/sora-editor) | Rosemoe | 方案文件编辑器 | LGPL-2.1 |

### 设计参考

| 产品 | 参考内容 |
| --- | --- |
| [三星键盘](https://www.samsung.com/) | 键盘整体的交互和外观 |
| [Gboard](https://play.google.com/store/apps/details?id=com.google.android.inputmethod.latin) | 键盘交互和外观，如大屏工具栏 |
| [首道双拼](https://sspai.com/post/108949) | 内置双拼方案 |
| [小鹤双拼/音形](https://flypy.cc/) | 内置双拼方案 |
| 自然码 | 内置双拼方案 |
| 微软双拼 | 内置双拼方案 |
| 智能ABC | 内置双拼方案 |
| 拼音加加 | 内置双拼方案 |
| [Colemak](https://colemak.com/) | Colemak 字母布局 |
| [Typewise](https://www.typewise.app/) | 蜂窝六边形布局 |
