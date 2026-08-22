<p align="center">
  <img src="./assets/readme/hero.gif" width="100%" alt="Codex 额度桌面小窗：每周剩余百分比和下次重置时间。">
</p>

# Codex Quota Desktop

一个很小的 Windows 桌面悬浮窗，用来查看 Codex 当前额度。

它会读取本机 Codex Desktop 的登录状态，并定时同步 ChatGPT/Codex usage 数据，然后在桌面右上角显示：

- 每周额度剩余百分比
- 下次重置时间

界面为简体中文，小窗置顶显示，可以拖动。

## 工作方式

脚本读取本机：

```text
%USERPROFILE%\.codex\auth.json
```

然后使用其中的 Codex 登录 token 调用只读 usage 接口：

```text
GET https://chatgpt.com/backend-api/wham/usage?supports_rewardless_invites=true
```

同步结果会保存为本地 JSON 文件，桌面小窗只读取这个本地文件。

## 隐私说明

- 不会把 token 写入仓库。
- 不会上传你的额度数据。
- 不会调用模型。
- 不会创建 Codex 任务。
- 不会消耗 Codex agent 额度。
- 默认每 60 秒读取一次 usage 数据。

注意：这是个人自用的非官方工具。接口结构如果未来变化，脚本可能需要调整。

## 使用方法

在 PowerShell 中进入项目目录：

```powershell
cd path\to\codex-quota-desktop
```

启动小窗：

```powershell
.\start_codex_quota_widget.bat
```

或直接运行：

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\codex_quota_launcher.ps1
```

## 创建桌面快捷方式

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\install_codex_quota_desktop_shortcuts.ps1
```

会创建一个快捷方式：

- `Codex额度`

如果桌面上存在旧版的 `关闭Codex额度` 快捷方式，安装脚本会自动删除它。

## 开机自启

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\install_codex_quota_startup.ps1
```

## 关闭

点击小窗右上角 `×` 即可关闭小窗和后台同步。

## 文件说明

| 文件 | 作用 |
| --- | --- |
| `codex_quota_fetch.ps1` | 读取 Codex usage 接口，生成本地 JSON |
| `codex_quota_fetch_loop.ps1` | 每 60 秒同步一次，并写入每周额度历史记录 |
| `codex_quota_widget.ps1` | WinForms 桌面悬浮窗 |
| `codex_quota_launcher.ps1` | 启动后台同步和小窗 |
| `install_codex_quota_desktop_shortcuts.ps1` | 创建桌面快捷方式 |
| `install_codex_quota_startup.ps1` | 创建开机自启快捷方式 |
| `launch_codex_quota_widget.vbs` | 隐藏窗口启动器 |
| `start_codex_quota_widget.bat` | 双击启动入口 |

## 本地生成文件

这些文件不会提交到 GitHub：

- `codex_quota_live.json`
- `codex_quota_history.csv`
- `codex_quota_fetch.log`

## 数据防抖

有时 usage 接口会短暂返回一组看起来像“新空窗口”的数据，例如每周额度突然变成 99%，下一次同步又恢复正常。脚本会把这种孤立跳变当作瞬时异常，先保留上一条可信数据；如果连续多次都返回同样的新窗口，才接受为真实变化。

## 许可证

MIT
