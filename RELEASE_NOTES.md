# EasyFind 6.0 简体中文补丁 v1

首个公开版本，适用于 EasyFind 6.0（Build 1034）官网/Developer ID 版本。

## 内容

- 主窗口、菜单、设置、欢迎助理和“新功能”窗口
- ShortcutRecorder 快捷键提示
- Sparkle 更新提示与进度界面
- AppleScript 操作名称与快捷指令说明
- 18 页中文帮助书
- 可回滚的 `apply.sh` / `uninstall.sh`

## 安装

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

- 本 Release 不包含 EasyFind 原版二进制，仅提供本地化资源补丁。
- ad-hoc 签名会导致 iCloud 同步等受限能力不可用。
- 帮助正文为机器辅助初译并完成术语统一，技术细节以原版英文帮助为准。
