EasyFind 6.0 中文补丁
=====================

兼容版本：EasyFind 6.0（Build 1034），官网/Developer ID 版本。

安装：
  chmod +x apply.sh uninstall.sh
  ./apply.sh /Applications/EasyFind.app

如应用目录不可写，脚本会自动请求 sudo 权限。

卸载并恢复原版：
  ./uninstall.sh /Applications/EasyFind.app

安装前会将原应用备份到：
  ~/Library/Application Support/EasyFind-zh-Hans/Backups/

说明：
- 补丁只包含本地化资源，不包含 EasyFind 原版二进制。
- 补丁使用 ad-hoc 签名，因此 iCloud 同步等受限能力可能不可用。
- EasyFind 升级后需要重新安装补丁。
