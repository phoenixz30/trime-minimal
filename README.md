# 极简五笔输入法 · Android

基于同文 Trime 3.3.13 的独立 Android 输入法。默认是「极点86·手机」方案和「极简主义」主题。

- 五笔86、临时小鹤双拼、英文词建议，以及数字、符号、表情面板。
- 长按空格离线语音输入，中英都可识别。自动插入标点，纯英文恢复大小写，每段语音省略句末标点。
- 可关联多份本地五笔词表，支持短码和同码权重。侧载词表可单独取消关联。
- 剪贴板历史在设备本地保存。输入法可读取系统剪贴板，当前 APK 没有 Android INTERNET 权限。

## 安装

从 [Releases](https://github.com/phoenixz30/trime-minimal/releases) 下载 trime-minimal-arm64.apk。
当前安装包为 ARM64（arm64-v8a），Android 清单最低版本为 API 21。仅此架构随本次发行提供。

安装后打开「极简五笔输入法」，按引导启用并选为当前输入法。首次使用语音需要授予麦克风权限。
正式版的包名为 com.osfans.trime.minimal，使用专用发布签名。后续同签名正式版可直接覆盖安装。

从 android-20261130 预览版升级时，需要先备份，再卸载预览版并安装正式版。两版签名不同，安卓无法直接覆盖。卸载会清除应用里的剪贴板历史和关联授权，请保留存放在公共目录里的词库原件，并在正式版里重新关联。

更多用法见 [Android 使用说明](android/README.md)。

## 对应源码及构建

本仓库保存改动的完整源码补丁及主题、输入方案、公开词频和构建脚本。
对应上游源码为 [osfans/trime 固定提交 b5cad1a](https://github.com/osfans/trime/tree/b5cad1a49095a3652e9188982de400ca3a653f37)，按其 .gitmodules 递归获取固定的子模块。下列命令将它和构建所需的公开词典准备到本仓库外的同级目录。

~~~powershell
git clone https://github.com/osfans/trime.git ../trime-base
git -C ../trime-base checkout --detach b5cad1a49095a3652e9188982de400ca3a653f37
git -C ../trime-base submodule update --init --recursive

New-Item -ItemType Directory -Force ../trime-dictionaries | Out-Null
git clone https://github.com/KyleBing/rime-wubi86-jidian.git ../trime-dictionaries/wubi
git clone https://github.com/rime/rime-pinyin-simp.git ../trime-dictionaries/pinyin
git clone https://github.com/rime/rime-double-pinyin.git ../trime-dictionaries/double
~~~

准备 JDK 25、Android SDK 37、Build Tools 37.0.0 以及上游 Gradle 配置固定的 NDK、CMake 和依赖。
设置 JAVA_HOME 和 ANDROID_HOME，确保 python 与 git 可用。建议所有构建路径仅用 ASCII 字符。

- 从 [Sherpa-ONNX 2.0.3](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.3) 下载 sherpa-onnx-static-link-onnxruntime-2.0.3.aar。
- 下载并解压 [双语 Zipformer Small](https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-small-bilingual-zh-en-2023-02-16.tar.bz2)，保留模型文件原名。
- 按 [Android 构建说明](android/README.md#源码和构建) 准备标点模型目录。下例把语音附件统一放在同级的 trime-models 目录。
- 正式版需要自有 PKCS12 签名文件，签名密钥别名为 trime-minimal-release。将密码仅设置到当前会话的 TRIME_RELEASE_STORE_PASSWORD 后运行。源码和附件不包含签名密钥。

~~~powershell
.\tools\build_trime_minimal.ps1 -TrimeSource ../trime-base -DictionarySource ../trime-dictionaries -SherpaAar ../trime-models/sherpa-onnx-static-link-onnxruntime-2.0.3.aar -ZipformerSource ../trime-models/sherpa-onnx-streaming-zipformer-small-bilingual-zh-en-2023-02-16 -PunctuationSource ../trime-models/punctuation -SherpaLicense ./licenses/Sherpa-ONNX-LICENSE.txt -Output ../trime-output -Release -SigningKeystore ../signing/trime-minimal-release.p12
~~~

脚本会应用补丁、校验模型摘要、运行单元测试并构建 APK。自行构建的 APK 签名会取决于本地签名密钥。
许可与精确上游版本见 [THIRD_PARTY.md](release/THIRD_PARTY.md)。
