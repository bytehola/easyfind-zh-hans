# EasyFind 6.0 简体中文版 v3

适用于 EasyFind 6.0（Build 1034）官网/Developer ID 版本。本版本提供默认直装版、Context640 直装版和轻量补丁版。

## 内容

- 主窗口、菜单、设置、欢迎助理和“新功能”窗口
- ShortcutRecorder 快捷键提示
- Sparkle 更新提示与进度界面
- AppleScript 操作名称与快捷指令说明
- 18 页中文帮助书
- 可回滚的 `apply.sh` / `uninstall.sh`
- 已授权直装应用 `EasyFind-6.0-zh-Hans-Direct.zip`
- 扩大内容匹配范围的直装应用 `EasyFind-6.0-zh-Hans-Context640.zip`

## 直装版

下载 `EasyFind-6.0-zh-Hans-Direct.zip`，解压后直接打开应用。

## Context640 直装版

下载 `EasyFind-6.0-zh-Hans-Context640.zip`。与默认直装版相比，“内容匹配”摘录从最多 160 字符扩大到 640 字符，匹配前上下文从 36 字符扩大到 128 字符。高亮范围已经验证保持正确。

实测长文本样本：默认版本返回 162 字符，Context640 返回 642 字符；高亮范围仍准确覆盖原搜索词。

## 补丁版

```bash
unzip EasyFind-6.0-zh-Hans-Patch.zip
cd EasyFind-6.0-zh-Hans-Patch
chmod +x apply.sh uninstall.sh
./apply.sh /Applications/EasyFind.app
```

## 校验

Release 同时提供 `SHA256SUMS.txt`。下载后执行：

```bash
shasum -a 256 -c SHA256SUMS.txt
```

## 注意

- 直装版包含修改后的 EasyFind 应用；补丁版仅包含本地化资源。
- Context640 是可选变体，默认直装版仍保持原版摘录长度。
- ad-hoc 签名会导致 iCloud 同步等受限能力不可用。
- 帮助正文为机器辅助初译并完成术语统一，技术细节以原版英文帮助为准。
