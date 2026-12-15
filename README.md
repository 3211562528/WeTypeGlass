# WeTypeGlass

给 Mac 版微信输入法的普通候选窗加上系统原生 Liquid Glass。保留微信绿色选中项和原有点击范围，单行玻璃主体高 28 pt，选中底色高 24 pt。浅色模式下，候选文字加深到接近系统拼音的颜色。

![白底下输入 nihao 的真实候选窗](docs/preview.png)

![切换到第二项](docs/selection.png)

## 安装前

仅支持下列环境。**没有本机 Apple 签名证书时会停止**。请在操作前保存正在输入的内容，关闭微信输入法设置和反馈窗口。

- Apple Silicon Mac，macOS 26 或更新版本，原生 arm64 终端。
- 腾讯原版微信输入法 **3.0.3（697）**，已安装在 `/Library/Input Methods/WeType.app`。要求完整原包摘要和腾讯签名匹配。其他版本、第三方修改版和旧试装版会被拒绝。
- Xcode 或命令行工具，包含 macOS 26 以上 SDK、Git、Clang 和系统 Python 3。缺少工具时可运行 `xcode-select --install`。
- 钥匙串中有可用于签名的 Apple Development 或 Developer ID Application 身份及对应私钥。可在 Xcode 的 Accounts 中管理开发证书。
- 有管理员授权，已启用 ABC 等备用键盘布局。请以普通用户执行命令。

这是非官方项目，会修改并重新签署本机的输入法副本。签名团队变更可能影响系统授权、更新和辅助组件。请先审阅 [下载脚本](install.sh)、[构建脚本](glass) 和 [交换逻辑](src/transaction.py)。无需关闭 SIP、Gatekeeper 或库验证。若系统拒绝启动，请恢复原版。

## 一条命令应用

```bash
curl -fsSL https://raw.githubusercontent.com/3211562528/WeTypeGlass/v1.0.0/install.sh | /bin/bash
```

命令从公开仓库下载 v1.0.0 源码，在本机编译、签名并校验。系统可能询问钥匙串访问和管理员授权。脚本会尝试暂时切换输入源，退出当前用户的微信输入法和 Finder 扩展，完成后切回。安装成功后在空白文本框输入 `nihao`，试试方向键、空格上屏和翻页。已经由此版本安装时，重复执行会跳过替换。

## 一条命令恢复

```bash
curl -fsSL https://raw.githubusercontent.com/3211562528/WeTypeGlass/v1.0.0/install.sh | /bin/bash -s -- restore
```

恢复使用安装时保留的腾讯原包，无需重新签名。更新微信输入法前请先恢复。若现装包已被其他工具或自动更新改写，脚本会停止，避免覆盖未知版本。旧试装版请先使用旧工具恢复。

## 先检查或离线运行

```bash
git clone --depth 1 --branch v1.0.0 https://github.com/3211562528/WeTypeGlass.git
cd WeTypeGlass
./glass check
```

| 命令 | 行为 |
| --- | --- |
| `./glass check` | 检查平台、版本、签名和安装记录，不替换应用 |
| `./glass rehearse` | 在临时副本中完成构建、签名、交换和恢复，不启动输入法 |
| `./glass apply` | 使用本地源码安装，交换前请求管理员授权 |
| `./glass restore` | 使用受保护的备份恢复，保留替换下来的副本 |
| `./tests/run.sh` | 在 macOS 图形会话中运行安装逻辑和模拟候选窗测试 |

多个签名身份可用时，先运行 `security find-identity -v -p codesigning`，再用 `WETYPE_IDENTITY=证书的40位指纹 ./glass apply` 指定其中一个。不要上传私钥或证书到仓库。

## 备份和验证范围

- 安装时在 `/Library/.WeTypeGlass-697-<本机签名包摘要>/` 保留原版，目录仅限管理员访问。请勿删除或移动。恢复后玻璃版会保存在 `/Library/.WeTypeGlass-retired-<随机值>/`，每份副本约占 530 MB。
- 只在本机构建 arm64 副本。主程序保留原权限和强化运行时，直接依赖的非系统库使用同一团队签名。脚本检查版本、目录摘要、签名、两处圆角参数和依赖项，交换后复验，失败时尝试交换回原版。
- 仓库只包含源码、测试和候选窗示例图。脚本不上传应用、钥匙串或词库。候选窗模块在进程内调整当前显示的富文本，不记录输入内容。
- 在一台 macOS 27.3 的 Apple Silicon Mac 上使用 Apple Development 签名实测了输入、选词、翻页和上屏。公开安装器已在同机的腾讯原版副本上演练。其他系统版本、不同字号、深色外观和 Developer ID Application 尚未全面实测。签名副本未经 Apple 公证，个别 Mac 的安全策略可能阻止运行。
- 玻璃采用 AppKit 的 `NSGlassEffectView` 和 Regular 样式。白色页面上会呈浅灰色。紧凑尺寸只用于原高 32 pt 的单行候选窗，展开后沿用原布局。

感谢 [LKRCharon/kairong-skills](https://github.com/LKRCharon/kairong-skills/tree/main/skills/wetype-macos-customization) 提供的 697 分层签名参考。本项目与腾讯、Apple 无隶属关系。
