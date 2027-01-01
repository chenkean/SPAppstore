# SPAppstore（简体中文）

> [!NOTE]
> 切换语言：[English](README.md) · [中文](README-CN.md)

> 是的，本项目几乎全部由 LLM 撰写。请自行斟酌。

沃尔沃 SPA Sensus 车载主机的应用商店。在车机中显示为 **Homebrew**（自制软件）。添加社区仓库，然后在中控屏上安装、更新和卸载应用。

> [!CAUTION]
> **安装非官方软件可能永久损坏你的车机。** 本软件按"现状"提供，不附带任何担保。你自担全部风险，作者不对任何损坏负责。**IHU 3.0、3.1 和 3.2 均已完整支持。**
>
> **IHU 3.0 和 3.1：切勿安装 1.1.3 或更早版本。** 这些旧版本可能导致车机反复重启。请使用[最新版本](../../releases/latest)。
>
> **车机是否反复重启？** 请参阅[反复重启的车机](docs/car-install.md#a-unit-that-keeps-restarting)。
>
> 应用对车机有完全访问权限。请只添加你信任的人的仓库。

> [!IMPORTANT]
> **本项目与沃尔沃没有任何关联**，**不包含也不提供任何沃尔沃 VBF 文件或固件。** Releases 页面上的 VBF 仅包含本应用。

## 安装

你需要一个格式为 **FAT32** 的 U 盘。

1. 从[最新版本](../../releases/latest)下载 `Homebrew_v<版本>.vbf`。文件名以 `_update.vbf` 结尾的是
   给已安装过 Homebrew 的车辆准备的。
2. 将其复制到 U 盘的**根目录**，不要放进文件夹。删除盘上其他所有 `.vbf` 文件。
3. 把 U 盘插入车机。
4. 车机会提示一个 **Gracenote** 更新——那就是本应用：安装它。
5. 安装完成后，保持 U 盘插入，锁车并静置 **4-5 分钟**。
6. 解锁车辆并重新启动。检查 **Homebrew** 是否出现在你的应用中。
7. 确认出现后，即可拔出 U 盘。

此后，Homebrew 可以自行从 U 盘安装 `.vbf` 文件，包括它自己的更新：几秒完成，无需上述步骤——打开 **仓库（Repositories）** 并按 **从 USB 安装（Install from USB）**。被替换的版本会保留，可随时回退。

要查找应用，打开 **仓库** 并按 **发现（Discover）**：它会列出 GitHub 上的公开仓库，每个仓库带一个 **添加（Add）** 按钮。点按仓库即可查看其中的应用。
[如何让你的仓库不出现在列表中](docs/repositories.md#being-found-or-not)。

**自动添加仓库（Add repositories automatically）**（同一页面与设置中）会在每次打开 Homebrew 时把 Discover 找到的全部仓库加入。默认关闭，不会安装任何东西。你移除的仓库不会被再次添加。

在 **应用（Apps）** 页面点选你想要的应用：它们会依次下载安装，每个显示进度。
当两个及以上应用有新版本时，**应用**和**已安装（Installed）**页面的 **全部更新（Update all）** 会依次更新它们，期间你可继续使用 Homebrew。

设置中的 **后台更新（Update in the background）** 会在车辆启动时自动完成同样的事（也包含 Homebrew）。默认关闭，先试运行一次，任何东西崩溃即自动关闭。[工作原理](docs/background.md)

设置中的 **通知（Notifications）** 让车机告诉你更新、新应用、新仓库，以及每个被安装或更新的应用。默认开启，每类通知各有一个开关。新仓库的发现每天搜索一次；关闭 *新仓库* 开关即可停止。[工作原理](docs/technical.md#repositories)

如果车机提示 *"a newer version is installed"（已安装更新版本）*，请参阅[安装到真实车机](docs/car-install.md)。

## 中文界面

Homebrew 出厂即为**全中文**：每个标签、按钮、提示和对话框。没有选择语言时，界面会先尝试系统语言，都匹配不上时**自动回退到中文**，因此中文车机上总是中文。随时可在 **设置 → 语言** 切换为英文或波兰语；选择会被记住，服务也会同步，因此你添加的仓库按下文顺序读取。

工作原理：屏幕上每个字符串在 QML 文件中以英文书写，由 `tr()` 翻译。每种语言是一个词典文件，例如 [qml/lang/zh-CN.json](qml/lang/zh-CN.json)：键为英文原文，值为屏幕显示内容。词典中缺失的字符串回退为英文，因此任何字符串都不会因疏漏而未显示。运行 `python tools/translations.py` 可检查各语言是否齐全；运行 `python tools/preview.py` 可在无车环境下查看界面。

改进中文或添加其他语言的方法见[翻译 Homebrew](docs/translating.md)。应用名称、作者所写的内容、通知和日志保持原文。

## GitCode 仓库

Homebrew 既支持 **GitCode** 也支持 **GitHub** 仓库，仓库不必在 GitHub 上也能添加。

优先读取哪个主机取决于界面语言：

| 界面语言 | `user/repo` 优先读取 | 之后 |
|---|---|---|
| 中文（默认） | GitCode | GitHub |
| 英文 | GitHub | GitCode |

当首选主机上不存在索引，或完全无法访问时，会尝试另一主机上的同一仓库，Homebrew 保留的地址变为实际可用的那个。GitCode 地址通过其 API v5 `raw` 端点读取，可提供软件包。

其他地址形式在两个主机上均可使用：`gitcode.com/user/repo`、`user/repo@branch`、`gitcode.com/user/repo/tree/branch/folder`，以及完整 `https://` 地址。全部见[制作与添加仓库](docs/repositories.md)。

## 代理加速

**设置 → 代理加速（Proxy acceleration）** 控制是否通过第三方服务 [gh-proxy.com](https://gh-proxy.com) 访问 GitHub。

- **默认开启**，首次使用无需设置；只有 **GitHub** 的地址（含安装包、图标、页面和索引）会走代理，GitCode 与其他网站始终直连。
- 若访问失败，会自动改用直连地址重试。
- **隐私提示**：开启后，你对 GitHub 的访问会经过 gh-proxy.com，该第三方服务可以看到你所请求的 GitHub 地址。若你不希望如此，请在设置中关闭；关闭后所有地址均直连。

## 自行编译

需要 Python 3.9 或更高版本、Git，以及首次构建时的网络连接。

```sh
pip install ziglang
python build.py car <XX>
```

`<XX>` 用两个大写字母替换，例如 `BC`。字母必须高于你此前安装过的任何版本，否则车机会拒绝该文件。

编译完成的 VBF 在 `build/car/`。按上述步骤安装。

## 日志：所有应用一个位置

Homebrew、Doom 和 Weather 把日志写到车机上同一个共享位置，各自一个文件夹：

```
\HDD3\homebrew\logs\<应用>\<程序>.log
```

**如果你制作应用，请同样把日志写在那里**，让所有日志都能集中找到。[应用日志写在哪里](docs/logging.md)
列出了规则，并提供一个帮你完成的 C 文件。

## 更多信息

* [制作与添加仓库](docs/repositories.md)
* [翻译 Homebrew](docs/translating.md)：屏幕如何翻译、如何添加语言
* [技术说明](docs/technical.md)：仓库、GitCode 与代理加速的工作原理
* [让你的应用进入默认列表](https://github.com/aaayd/SPAppstore-Repo#add-your-app)：向 SPAppstore-Repo 提 Pull Request
* [应用日志写在哪里](docs/logging.md)：写给所有应用作者
* [应用更新](docs/updating.md)
* [后台更新](docs/background.md)
* [同意后会共享什么](docs/telemetry.md)：完整清单，以及永远不会发送的内容
* [自动构建与发布](docs/releasing.md)
* [技术说明](docs/technical.md)：工作原理、测试情况与待办事项

## 许可

[PolyForm Noncommercial 1.0.0](LICENSE.md)：任何非商业用途均可使用、修改和传播。禁止出售，或
出售其副本及修改版本。源码人人可读，但这不是"开源"许可。

> [!IMPORTANT]
> **向他人收取安装费用严格违反本软件许可。** 对实现本软件仓库方案的任何应用（完整或部分、修改或未修改）收费或安装，同样违反。

许可不覆盖任何仓库中的应用：那些是各自作者条款下的独立程序。第三方代码保留其
各自的许可（[THIRD-PARTY.md](THIRD-PARTY.md)）。

## 致谢

**感谢**这些作品及其分享：

* [OpenIHU](https://github.com/x119/OpenIHU)
* **Saki**（[sensus-capture](https://github.com/sls13n/sensus-capture)）
* **madboydwg**（[vbf-usb-pack](https://github.com/madboydwg/vbf-usb-pack)）

第三方代码许可：[THIRD-PARTY.md](THIRD-PARTY.md)。

SPAppstore 是独立项目。它不是 OpenIHU 或 Volvo Cars 的组成部分、关联方或背书方。
