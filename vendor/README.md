# Vendored source packages

这里**完整收录**两个上游仓库的工作树（不含 `.git`），用于离线搬运和审计。
它们不是 skills：`install.sh` 不会安装它们，也不要把它们改写成 `SKILL.md`。
安装、升级和运行都按各自仓库的 README / 插件清单执行。

| 包 | 版本 | 提交 | 许可证 | 上游安装方式 |
| --- | --- | --- | --- | --- |
| [`who-ate-my-flops`](who-ate-my-flops/) | 0.1.0 | `20577a5af7c9be58cbca61a131222f781b8745a7` | Apache-2.0 | `awesome-skills extras install who-ate-my-flops` + Claude Code / Codex 插件市场 |
| [`OpenResearch`](OpenResearch/) | 0.2.30 | `e9b80a661ef260729816b3e2675f2143f64ffa34` | MIT | `awesome-skills extras install openresearch`（`--build` 构建），或桌面应用 / `orx` CLI |

机器可读来源记录在 [`sources.json`](sources.json)。

`scripts/pack.sh` 会把 `vendor/` 一起打进离线 tar.gz；`install.sh` 和
`bin/awesome-skills` 不读取这个目录。

## who-ate-my-flops

完整内容包含 `.claude-plugin/`、`.codex-plugin/`、`.agents/`、`skills/`、
`template/`、`tools/`、`assets/`、README 和 LICENSE。

先暂存完整源码（也可直接使用仓库里的本目录）：

```sh
./bin/awesome-skills extras install who-ate-my-flops
# 默认：~/.local/share/awesome-skills/who-ate-my-flops
```

按上游 README 的流程，把插件市场指向暂存目录（本地路径或该目录的 Git URL）：

**Claude Code**

```text
/plugin marketplace add <path-to>/awesome-skills/vendor/who-ate-my-flops
/plugin install who-ate-my-flops@openperfagent
```

**Codex**

```bash
codex plugin marketplace add <path-to>/awesome-skills/vendor/who-ate-my-flops
codex plugin add who-ate-my-flops@openperfagent
```

安装后使用 `/who-ate-my-flops:init`、`/who-ate-my-flops:diagnose`、
`/who-ate-my-flops:optimize`（Codex 用 `$who-ate-my-flops:...`）。工作区、报告和
复现命令的说明见该目录的 `README.md`。

## OpenResearch

完整内容包含 Rust workspace、`ui/`、`agent-skills/`、`.agents/skills/`、
`.github/`、demo、文档和 LICENSE。

通过 awesome-skills 暂存源码（默认复制到
`~/.local/share/awesome-skills/openresearch`）：

```sh
./bin/awesome-skills extras install openresearch
./bin/awesome-skills extras install openresearch --build  # pnpm + cargo
```

上游的用户安装方式是桌面应用或 CLI：

- 桌面应用：<https://openresearch.sh>
- CLI：`curl -LsSf https://openresearch.sh/install.sh | sh`，然后 `orx up`

从本目录的源码构建时，按上游 `README.md` / `AGENTS.md` 的说明执行，例如：

```bash
cd vendor/OpenResearch/ui
pnpm install
pnpm build
cd ..
cargo build --release
```

构建需要 Rust、Node/pnpm 和对应的系统依赖；`cargo`/`pnpm` 会按上游配置访问依赖源。
这属于上游自己的安装流程，不是 awesome-skills 安装器的一部分。
