# <span id="前言">🐦VScodeConfigByFlutter</span>

![Editor VS Code](https://img.shields.io/badge/editor-VS%20Code-0369a1) ![Framework Flutter](https://img.shields.io/badge/framework-Flutter-6355b9)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、目录结构](#repository-layout)
- [二、配置注入脚本](#repository-script-flows)
  - [【MacOS】💉VSCode配置注入@当前项目.command](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：25（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[**VSCodeConfigByFlutter 官网**](https://jobskits.github.io/VSCodeConfigByFlutter/) · [本地打开官网](./.官网/index.html)

[目录结构](#repository-layout) · [配置注入流程](#repository-script-flows)

本仓集中保存 Flutter 项目的 Visual Studio Code 配置与注入入口。

## 一、<span id="repository-layout">目录结构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
🐦VScodeConfigByFlutter/
├── README.md / LICENSE / icon.png
├── extensions.json                        # 扩展建议
├── launch.json                            # 调试启动配置
├── settings.json                          # 项目编辑设置
├── tasks.json                             # 项目任务
└── 【MacOS】💉VSCode配置注入@当前项目.command/
```

`settings.json` 的 CMake 源码目录为 `${workspaceFolder}/linux`，按当前打开的 Flutter 工程解析，不依赖配置作者的仓库位置；工程需包含 Linux 平台目录才能使用这项构建配置。变量语义见 [CMake Tools 官方说明](https://github.com/microsoft/vscode-cmake-tools/blob/main/docs/cmake-settings.md)。FVM / Dart SDK 位置同样使用工程内相对路径；复制工程时须按其版本配置准备实际 SDK。

## 二、<span id="repository-script-flows">配置注入脚本</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">[【MacOS】💉VSCode配置注入@当前项目.command](./【MacOS】💉VSCode配置注入@当前项目.command/【MacOS】💉VSCode配置注入@当前项目.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 下载本仓指定的配置版本，并替换脚本包装目录上一级工程的 `.vscode`。

* 把入口放到目标项目根目录后运行，目标始终是脚本所在目录；精确输入 `YES` 才下载并替换。需要 Python 3 与 Git。
* `--dry-run` / `DRY_RUN=1` 只显示目标和来源，不联网、不写文件；非交互写入会被拒绝。
* 先浅克隆到同盘临时目录，禁用 Git hooks 与隐式子模块递归，并限制下载为 180 秒。克隆失败不改变旧 `.vscode`。
* 只接受非空、非符号链接的四份 UTF-8 配置：`settings.json`、`extensions.json`、`launch.json`、`tasks.json`。保留 JSONC 注释与尾逗号，不把 README、脚本或仓库元数据装进配置目录。
* 下载和复制完成后，把原目录移动到唯一的 `.vscode-backup-*/.vscode`，再重命名新目录。发布失败会尝试恢复原目录；若目标被其它程序占用，保留备份并报告位置。
* 备份保留在项目内，核对新配置后自行归档。目标 `.vscode` 为符号链接、外部 Git 定位变量或配置缺失时停止；不要在运行期间同时编辑该目录。

```sh
./【MacOS】💉VSCode配置注入@当前项目.command/【MacOS】💉VSCode配置注入@当前项目.command --dry-run
```

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
