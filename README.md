# EasyFind 6.0 简体中文版

面向 [EasyFind](https://www.devontechnologies.com/apps/easyfind) 6.0（Build 1034）的社区汉化补丁。

Release 同时提供两种形式：

- **直装版**：包含已授权的 EasyFind 6.0 汉化应用，解压后可直接运行。
- **ContextLines 直装版**：按匹配行上下各 N 行显示内容，并提供原生设置项。
- **补丁版**：仅包含本地化资源，可应用到本地正版 EasyFind，并支持备份和回滚。

![通用设置](evidence/final-settings-general.png)

## 汉化范围

- 主窗口、工具栏、搜索选项和结果视图
- 应用菜单、右键菜单和 Finder 服务名称
- 通用、文件内容、更新三个设置页
- ShortcutRecorder 快捷键录制提示
- Sparkle 更新提示、权限提示和进度窗口
- 欢迎助理 6 张幻灯片
- “EasyFind 新功能”窗口
- AppleScript 操作说明与快捷指令动作名称
- 帮助书 18 个中文页面

共包含 510 条字符串映射和 18 个帮助页面。

## 安装直装版

从 GitHub Releases 下载 `EasyFind-6.0-zh-Hans-Direct.zip`，解压后打开其中应用。首次运行如被 Gatekeeper 拦截，请在 Finder 中右键应用并选择“打开”。

如果希望检查器中的“内容匹配”按行显示上下文，请下载 `EasyFind-6.0-zh-Hans-ContextLines.zip`。该版本在 `设置 › 通用 › 结果` 增加“内容匹配上下文”输入框，可直接填写 `0–100` 行，也可从下拉菜单选择常用值，默认上下各 2 行。文件中每一处匹配都会扩展为上下文，重叠或相邻范围自动合并；每个独立区段使用单独外框显示，并保留换行和全部搜索高亮。

## 安装补丁版

从 GitHub Releases 下载 `EasyFind-6.0-zh-Hans-Patch.zip`，解压后执行：

```bash
cd EasyFind-6.0-zh-Hans-Patch
chmod +x apply.sh uninstall.sh
./apply.sh /Applications/EasyFind.app
```

应用目录不可写时，脚本会自动请求 `sudo`。安装前会将原应用备份到：

```text
~/Library/Application Support/EasyFind-zh-Hans/Backups/
```

卸载并恢复原版：

```bash
./uninstall.sh /Applications/EasyFind.app
```

## 系统要求

- macOS 15 或更高版本
- EasyFind 6.0（Build 1034），官网/Developer ID 版本
- Apple 命令行工具中的 `codesign`、`plutil`、`ditto`

## 已知限制

- 原包的团队标识、应用标识与 iCloud Key-Value 权限无法与 ad-hoc 签名共存，因此已存储搜索的 iCloud 同步可能不可用。
- 主窗口加号按钮的辅助功能标签可能仍为 `Add`，正常视觉界面不显示该词。
- Apple Help 的压缩搜索索引沿用原英文索引；帮助正文为中文，但中文关键词搜索命中率可能有限。
- 帮助正文为机器辅助初译并经过术语统一与抽查，技术细节如遇歧义应以原版英文帮助为准。
- EasyFind 升级后需要重新运行补丁。

## 从源码构建

需要用户自行提供合法获取的 EasyFind 6.0：

```bash
uv venv --python 3.13 .venv
./scripts/build_localized_app.sh /Applications/EasyFind.app
./scripts/build_patch_release.sh
./scripts/build_direct_release.sh
./scripts/build_context_release.sh
```

仅校验翻译资源：

```bash
uv run --python 3.13 scripts/validate_translations.py
```

生成帮助书时可选安装 HTML 依赖：

```bash
uv pip install --python .venv/bin/python -r requirements-dev.txt
```

## 项目结构

```text
keys/          从 EasyFind 提取的本地化键
translations/ 中文值、欢迎页 JSON、Sparkle 翻译和补丁 entitlements
resources/    预生成的简体中文帮助书
scripts/      构建、校验和 Release 打包脚本
tools/        帮助书翻译与内容摘录扩展工具
sources/       ContextLines 按行设置补丁的 Objective-C 源码
patch/        Release 中 apply.sh / uninstall.sh 的源文件
evidence/     不含个人数据的界面截图
```

## 版权与免责声明

EasyFind、DEVONtechnologies 及相关名称、图标和原应用代码归其权利人所有。本仓库与 DEVONtechnologies 无隶属或背书关系。直装版由项目维护者声明已获发布授权；补丁版用户必须自行合法获取 EasyFind，并遵守其许可协议。如权利人认为发布内容需要调整，请联系仓库维护者处理。

项目原创脚本采用 MIT License；翻译文本在可主张权利的范围内按同一许可证提供。
