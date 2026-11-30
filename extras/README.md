# 可选独立工具

`extras/` 把四个和技能安装分开的工具/源码包收进 awesome-skills：

| 工具 | 版本 | 内容 | 安装位置 |
| --- | --- | --- | --- |
| [rtk](https://github.com/rtk-ai/rtk) | 1.2.1 | 单个二进制 | `~/.local/bin/rtk` |
| [worktrunk](https://github.com/max-sixty/worktrunk) | 0.83.0 | `wt` + `git-wt` | `~/.local/bin/{wt,git-wt}` |
| [OpenResearch](https://github.com/alphaXiv/OpenResearch) | 源码 | 完整 checkout（`vendor/OpenResearch`） | 默认 `~/.local/share/awesome-skills/openresearch` |
| [who-ate-my-flops](https://github.com/OpenPerfAgent/who-ate-my-flops) | 0.1.0 | 完整插件 checkout（`vendor/who-ate-my-flops`） | 默认 `~/.local/share/awesome-skills/who-ate-my-flops` |

这些工具**不通过 `skills/` 安装器**，由 `awesome-skills extras` 单独处理；
`--with-extras` 可以在装技能时顺带安装。

## 命令

```sh
./bin/awesome-skills extras list
./bin/awesome-skills extras status

# 只装 rtk + worktrunk
./bin/awesome-skills extras install rtk,worktrunk

# 装全部（OpenResearch / who-ate-my-flops 默认只复制源码）
./bin/awesome-skills extras install all

# 单独暂存两个插件/源码包
./bin/awesome-skills extras install openresearch
./bin/awesome-skills extras install who-ate-my-flops

# 装技能时顺带装 extras
./install.sh --tool auto --with-extras rtk,worktrunk

# 卸载
./bin/awesome-skills extras uninstall rtk,worktrunk
```

`--with-extras` 和 `extras install` 默认把二进制放到 `~/.local/bin`。自定义：

```sh
./bin/awesome-skills extras install rtk,worktrunk --bin ~/bin
```

## rtk

装完二进制后，它不会自动改任何 agent 配置。需要时：

```sh
rtk init --global       # 写入全局 agent 指令/钩子
rtk init                # 只对当前项目生效
rtk init --show
rtk init --uninstall
```

详见 [rtk/README.md](rtk/README.md)。

## worktrunk

worktrunk 的 `wt switch` 需要 shell 集成才能改变当前 shell 的目录：

```sh
wt config shell install
exec bash -l
```

之后用 `wt` 调用；直接用 `~/.local/bin/wt` 会绕过 shell 函数。`git wt ...` 也不会
切换目录。

详见 [worktrunk/README.md](worktrunk/README.md)。

## who-ate-my-flops

这是完整的 Claude Code / Codex 插件源码。默认复制到：

```text
~/.local/share/awesome-skills/who-ate-my-flops
```

然后按上游插件市场流程安装（不会拆成普通 skills）：

```text
# Claude Code
/plugin marketplace add ~/.local/share/awesome-skills/who-ate-my-flops
/plugin install who-ate-my-flops@openperfagent

# Codex
codex plugin marketplace add ~/.local/share/awesome-skills/who-ate-my-flops
codex plugin add who-ate-my-flops@openperfagent
```

`extras install who-ate-my-flops` 只负责把完整源码放到本地并打印这些命令；
插件市场仍然是它自己的安装流程。

## OpenResearch

`vendor/OpenResearch` 是完整源码。默认只复制到目标目录，不联网、不构建：

```sh
./bin/awesome-skills extras install openresearch
# 默认目录：~/.local/share/awesome-skills/openresearch
```

然后按上游流程构建：

```sh
cd ~/.local/share/awesome-skills/openresearch/ui
pnpm install
pnpm build
cd ..
cargo build --release
```

也可以让安装器执行同样的上游流程：

```sh
./bin/awesome-skills extras install openresearch --build
```

`--build` 需要 Rust、Node/pnpm 和对应系统依赖，`pnpm`/`cargo` 可能会访问依赖源。
构建成功后 `target/release/orx` 会复制到 `~/.local/bin/orx`。这不是离线构建：
离线机器只建议复制源码，构建依赖需要自行准备。

## 离线 payload

rtk/worktrunk 的二进制由 `scripts/fetch-extras.sh` 生成：

```sh
sh scripts/fetch-extras.sh --all   # x86_64 + aarch64
```

产物：

```text
extras/rtk/<arch>/rtk
extras/worktrunk/<arch>/{wt,git-wt}
extras/manifest.tsv
```

Release 包会包含这些文件；`extras install` 会逐个核对
`extras/manifest.tsv` 里的 SHA-256，任何不匹配都会中止。生成目录被 gitignore，
它们会随 release 一起打包，但不需要提交到仓库。

## 许可证

- rtk：Apache-2.0 + 其 engine 许可证，见 `licenses/rtk-*`
- worktrunk：MIT，见 `licenses/worktrunk-LICENSE-MIT.txt`
- OpenResearch：MIT，见 `../vendor/OpenResearch/LICENSE` 和
  [OpenResearch README](../vendor/OpenResearch/README.md)
- who-ate-my-flops：Apache-2.0，见 `../vendor/who-ate-my-flops/LICENSE`

## 测试

```sh
sh tests/test-extras.sh
```

测试用临时目录和假 payload，不联网、不改真实 `~/.local`。
