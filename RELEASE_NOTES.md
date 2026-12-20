# EasyFind 6.0 简体中文版 v4

适用于 EasyFind 6.0（Build 1034）官网/Developer ID 版本。本版本提供默认直装版、ContextLines 直装版和轻量补丁版。

## 内容

- 主窗口、菜单、设置、欢迎助理和“新功能”窗口
- ShortcutRecorder 快捷键提示
- Sparkle 更新提示与进度界面
- AppleScript 操作名称与快捷指令说明
- 18 页中文帮助书
- 可回滚的 `apply.sh` / `uninstall.sh`
- 已授权直装应用 `EasyFind-6.0-zh-Hans-Direct.zip`
- 按行显示内容匹配上下文的直装应用 `EasyFind-6.0-zh-Hans-ContextLines.zip`

## 直装版

下载 `EasyFind-6.0-zh-Hans-Direct.zip`，解压后直接打开应用。

## ContextLines 直装版

下载 `EasyFind-6.0-zh-Hans-ContextLines.zip`。在 `设置 › 通用 › 结果` 的“内容匹配上下文”中可选择 0、1、2、3、5、10 行，默认上下各 2 行。匹配行、上下文行和搜索高亮会一起显示。

实测多行样本：默认“上下各 2 行”返回匹配行及上下各 2 行；高亮范围仍准确覆盖原搜索词。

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
- ContextLines 是可选变体，默认直装版仍保持原版单行行为。
- ad-hoc 签名会导致 iCloud 同步等受限能力不可用。
- 帮助正文为机器辅助初译并完成术语统一，技术细节以原版英文帮助为准。
