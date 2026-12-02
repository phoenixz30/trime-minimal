# 第三方源码、模型和许可

- 同文 Trime Android 原始代码及补丁中的衍生部分，遵循上游 [GPL-3.0](https://github.com/osfans/trime/blob/b5cad1a49095a3652e9188982de400ca3a653f37/LICENSE) 和每个源文件标注的许可。固定提交 b5cad1a49095a3652e9188982de400ca3a653f37，依赖提交由同一版本的 .gitmodules 和 Git 子模块记录确定。许可证、作者清单见 licenses/。
- [极点五笔86](https://github.com/KyleBing/rime-wubi86-jidian/tree/4d08110b8080f6577dad733ada7e5ae5c5e878fd)，MIT。构建使用公开主词典，将其 import_tables 清空。
- [简体拼音](https://github.com/rime/rime-pinyin-simp/tree/0c6861ef7420ee780270ca6d993d18d4101049d0)，Apache 2.0。[小鹤双拼辅助方案](https://github.com/rime/rime-double-pinyin/tree/01a13287cbd27819be1c34fa1ddc1b3643d5001b)，GPL-3.0。两者与公开五笔数据的许可证随 APK 打包。
- 英文词频和相邻词频从 Tatoeba 的 CC0 英文句子导出生成，来源和校验见 tools/build_trime_english.py。
- [Sherpa-ONNX 2.0.3](https://github.com/k2-fsa/sherpa-onnx/tree/v2.0.3) 及双语 Zipformer 模型，随包保留 Apache 2.0 声明。具体模型与二进制 SHA-256 见构建脚本。
- FunASR CT-Transformer 和 Edge-Punct-Casing 标点模型为 Sherpa-ONNX 发布的 INT8 转换版，Apache 2.0，作者及来源见 tools/trime-assets/punctuation-NOTICE.txt。

仓库根目录的 MIT 授权适用于已有原创脚本和配置。第三方组件和对其源码的修改遵循各自适用的许可。
