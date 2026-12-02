# 「极简主义」离线自建版

应用 ID 为 `com.osfans.trime.minimal`。新安装后，在系统设置启用并选中本输入法即可。APK 唯一内置主题和默认配色均为「极简主义」，默认输入方案为「极点86·手机」，内置公开五笔词典和临时小鹤双拼所需词典。首次启动使用应用存储。已有自定义方案、主题和本机词表可继续从原 Rime 目录加载。

## 使用

- 在「词库」中点「添加关联文件」，可直接关联多份本地五笔 `.dict.yaml` 原表（如扩展词库和行政区划词库）、`mobile_shared.dict.yaml` 或 UTF-8 制表符分隔文本。每行依次为词、1～4 位五笔码、可选权重和可选备注。支持单字、含空格的词和最长 64 个字符的词。以 `z` 开头的编码留给小鹤双拼，原表里无法用手机字母键输入的编码会跳过。
- 外接词条在内置词和永久词的同码候选之后，按权重从高到低排序。空白权重按 0，同权重按文件关联顺序和表内顺序，同词同码优先采用先读到的记录。每份源文件最多 8 MiB，合计缓存最多 16 MiB。每次打开键盘时检查改动，也可点「立即刷新」。某份文件读取或校验失败时，继续使用该文件上次有效的词条。点列表中的文件可单独取消关联，共有词条仍可通过其他文件使用。
- 打开应用进入「词库」首页。尚未启用时，应用引导你前往 Android 设置启用输入法。启用后返回应用，点「选择输入法」打开系统输入法列表。选中「极简五笔输入法」后，如尚未授予麦克风权限，引导会提示语音输入需要此权限。点「确定」打开系统授权弹窗，也可跳过，日后长按空格时再申请。按住空格使用内置中英双语 Zipformer，松手后在本机识别、补标点并上屏。

- 功能栏为菜单、剪贴板、编辑、表情和收起。点铅笔图标后，功能栏显示「日期、时间、日期时间、星期、年月」，点选即可输入对应内容。符号页底排切换中文与英文，表情页底排切换 Emoji 与数学。底排从左到右为切换、空格、退格和返回。两种面板都可在内容区连续滚动。
- 英文候选先显示一行。点右侧箭头展开，再向下滚动浏览词库中的其余补全、纠错或下一词，点选才上屏。字母键盘按住空格录音，松手识别，语音状态显示在顶部候选区。「符号」在「123」左侧。点回车左侧的「中／英」键切换语言。斜杠在符号页。中英文键盘都可自动识别普通话或英语，中文和中英混读会补标点，纯英文会补标点并恢复大小写。每段语音的最后一句不带句末标点。中文输出简体。麦克风仅用于本机转写。数字 `@` 仍提供五个邮箱后缀。
- 点剪贴板打开原生剪贴板历史。点历史条目粘贴，长按条目可固定（或取消固定）、删除或分词。剪贴板监听和提示可在设置里管理。此页面仅有剪贴板页。

## 源码和构建

在项目根目录运行 `tools/build_trime_minimal.ps1`，传入干净的同文源码目录、Sherpa-ONNX AAR、已解压的中英双语 Zipformer 文件目录、`-PunctuationSource` 标点模型目录和输出目录。先准备 Temurin 25、同文原版构建所需的 Android SDK、NDK、CMake、Git 和 Python。建议将构建目录放在纯 ASCII 路径。同文源码须已检出 `b5cad1a49095a3652e9188982de400ca3a653f37` 且已初始化递归子模块。

正式 APK 加上 `-Release -SigningKeystore <本地 PKCS12 路径>`，密钥别名为 `trime-minimal-release`。构建前在当前 PowerShell 会话设置环境变量 `TRIME_RELEASE_STORE_PASSWORD`，构建后清除该变量。签名密钥和密码不得放入源码包。

构建从 `-DictionarySource` 指定目录下的 `wubi`、`pinyin`、`double` 上游仓库读取固定 Git 对象。默认目录为 `.runtime/release-upstream`，词典版本和许可见 `release/THIRD_PARTY.md`。安装包只包含公开词典，个人永久词表通过用户目录加载。

识别使用 [Sherpa-ONNX 2.0.3](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.3) 和 [2023-02-16 小型中英双语 Zipformer](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/online-transducer/zipformer-transducer-models.html)。编码器和联合网络使用 INT8，解码器使用 FP32。构建时校验文件，运行时从 APK 内加载。标点模型来自 [Sherpa-ONNX 官方发布](https://github.com/k2-fsa/sherpa-onnx/releases/tag/punctuation-models)。将 `sherpa-onnx-punct-ct-transformer-zh-en-vocab272727-2024-04-12-int8` 的 `model.int8.onnx` 保存为 `zh-en.int8.onnx`，将 `sherpa-onnx-online-punct-en-2024-08-06` 的 `model.int8.onnx` 和 `bpe.vocab` 保存为 `en.int8.onnx` 和 `en.vocab`，三个文件放入 `-PunctuationSource` 指定的目录。英文标点 API 名称里的 Online 指流式处理，推理在设备本机完成。词频表来自 Tatoeba 2026-11-28 的 [CC0 英文导出](https://downloads.tatoeba.org/exports/per_language/eng/)，源文件 SHA-256 记录在 `tools/build_trime_english.py`。

## 手机上验收

先开启飞行模式并关闭 Wi-Fi。检查五笔、小鹤、铅笔图标里的日期和时间选项、三类英文建议和空格语音，并分别从中英文界面各说一次普通话和英语，核对中英文标点、英文句首大写和简体中文输出。检查横竖屏面板、数字长按、邮箱后缀及切换后的语言状态。

用测试文本验证剪贴板监听、历史展示、复制、粘贴与历史清除，确认剪贴板只有一页。
