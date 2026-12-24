# Selkie’s Salvage & Co. ｜ 塞尔姬打捞公司 · 简体中文补丁

[下载 Windows 汉化补丁](https://github.com/QianLieXian/Selkie-Salvage-Chinese-Patch/releases/latest/download/Selkie-Salvage-ZH-CN.bat) · [游戏原版](https://store.steampowered.com/app/4984870/) · [反馈问题](https://github.com/QianLieXian/Selkie-Salvage-Chinese-Patch/issues/new)

适配 Windows 版 Steam Build **26396432**，汉化日期 **2026-12-24**。本项目为非官方中文补丁，需要自行安装游戏。

## v1.0.2 更新

补齐修灯、收音机、趴桌打盹等 5 个动作分支和 6 句试玩版对白。修复满载、磁铁开关、超频冷却、好运奖励、自动驾驶、海域清理、改键、删档二次确认、升级上限和完整版提示的漏译。

**从 v1.0.0 或 v1.0.1 升级**　退出游戏，用新版 BAT 替换旧 BAT，运行后按 **1**。旧补丁目录会自动备份，无需先卸载。

## 安装

1. 退出游戏。在 Steam 库里右键游戏，选择「管理 → 浏览本地文件」。
2. 把下载的 **Selkie-Salvage-ZH-CN.bat** 放在 **Selkie.exe** 和 **Selkie.pck** 旁边，双击后按 **1**。
3. 出现「安装成功」后，照常启动游戏。看到「打捞公司」招牌就说明汉化已加载。

补丁内置字体，安装时无需联网。运行环境为 Windows 10 / 11 和系统自带的 Windows PowerShell 5.1。请下载 Releases 里的 BAT，Source code 是供维护者使用的源码。

### 想换回英文？

退出游戏，重新运行 BAT，按 **2**。若无法进入游戏，可直接将本补丁生成的 override.cfg 移出游戏目录。确认停用后，可以移走 Selkie-ZH 文件夹。重新安装时会备份上次的补丁目录。

### 常见问题

- **其他模组已有 override.cfg**　补丁会停止安装，避免覆盖其他模组。请先确认原配置用途并妥善备份。
- **换盘后失效**　配置中保存了中文脚本的绝对路径，搬家后再运行一次 BAT 并按 1 即可。
- **游戏更新后提示版本不匹配**　请勿强行跳过检查。游戏更新后，汉化可能跟进不及时，欢迎在 [Issues](https://github.com/QianLieXian/Selkie-Salvage-Chinese-Patch/issues/new) 留言。附上游戏 Build、所在场景、触发步骤或截图，方便定位。
- **只想保留对白**　在 Selkie-ZH 文件夹里创建空文件 disable-cues.txt，重启即可关闭额外的声音提示。移走文件即可恢复。

## 汉化范围

- 主菜单、存档、按键、画面与音量设置、暂停菜单、地图、商店和教程。
- 55 组升级名称及说明、20 件宝物的相关文本、剧情对白、手电筒互动和隐藏交谈。
- 招牌、操作黑板、门牌、两张设计图、隐藏留言和漫画配有中文图层。保留原作人名签名及发行商标识。
- 对白沿用游戏逐字显示和事件顺序。浮漂、拖网、广播等提示跟随声音触发。电台串场无法可靠辨认逐句内容，仅显示声音提示。

已进入游戏检查菜单、开场、商店和驾驶地图，并逐项检查教程及升级说明。尚未逐周目通关。特殊手柄、改键或后期随机事件可能仍有漏译，欢迎反馈。

## 汉化原理和构建

通过 Godot 的 override.cfg 加载外置中文脚本。场景载入时替换可见文本，运行中跟踪地图数值和任务提示的变化。贴图中文在本机叠加，游戏 EXE、PCK 和存档不参与修改。

| 文件 | 用途 |
| --- | --- |
| src/cn.gd | 场景文字替换、字体选择、图层合成和声音提示 |
| src/zh-CN.json | 中文词表，键为原文 UTF-8 的 SHA-256，保留大小写及换行 |
| src/art.json | 图层的文字、位置、颜色和字号 |
| install.ps1、template.txt | 安装、停用与版本校验 |
| required.json | 固定检查 17 句柜台对白、22 项界面词条和 13 条教程的原文摘要 |
| build.ps1 | 检查必需译文后构建单文件 BAT |

在仓库根目录用 Windows PowerShell 运行 `powershell -NoProfile -File .\build.ps1`。构建脚本只打包明确列出的文件。原版 Selkie.pck 校验值为 `B9C8DEC6109D3C222DB60575130D583F5C1802A5093273F5115D21B29AE01E84`。

## 字体与授权

对白和菜单使用 [站酷快乐体](https://github.com/googlefonts/zcool-kuaile)，部分标题使用 [缝合像素字体](https://github.com/TakWolf/fusion-pixel-font) 简体中文 12 像素比例版，正文优先使用系统中文字体。随附字体按 SIL Open Font License 1.1 分发，详见 [快乐体许可](src/OFL-ZCOOLKuaiLe.txt) 和 [像素字体许可](src/OFL-Pixel.txt)。

游戏版权及商标归原权利人所有。仓库与补丁不包含游戏程序、原版贴图、音频或存档。
