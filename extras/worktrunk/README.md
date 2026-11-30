# worktrunk 使用说明

Worktrunk 是 git worktree 管理器，核心命令是 `wt`，适合同时跑多个 AI agent 的
并行工作流。安装器放入两个二进制：

```text
~/.local/bin/wt        # 主命令
~/.local/bin/git-wt    # 让 git wt ... 也可用
```

```sh
wt --version           # wt v0.83.0
git wt --version
```

## 1. 必做：shell 集成

`wt switch` 需要改变**当前 shell** 的目录。子进程无法改变父 shell 的目录，所以
worktrunk 通过 shell 函数实现；不装集成时，`wt switch` 只会打印路径。

```sh
wt config shell install     # 写入 shell rc（bash/zsh/fish 等）
# 然后重开一个 shell，让包装函数生效
```

重要细节：

- 集成后要用 **`wt` 这个名字**调用；直接跑二进制路径（如 `~/.local/bin/wt`）会绕过
  包装函数，当前目录不会切换。
- `git wt ...` 也绕过包装函数，适合不需要切换目录的操作。
- 卸载集成：`wt config shell uninstall`。
- 查看集成代码：`wt config shell init`（手动配置时用）。
- 查看主题：`wt config shell show-theme`。

## 2. 配置

```sh
wt config create            # 创建用户配置 ~/.config/worktrunk/config.toml
wt config create --project  # 创建项目配置 .config/wt.toml（可提交）
wt config show              # 显示配置文件和路径
```

用户配置里可以设置 worktree 路径模板、LLM commit 配置、hooks 等。
详见 <https://worktrunk.dev/config/>。

## 3. 日常用法

```sh
wt switch --create feature   # 新建分支 + worktree 并切过去（简写 -c）
wt switch feature            # 切到已有 worktree
wt switch                    # 不带参数：打开交互式选择器
wt list                      # 列出 worktree、分支、状态
wt list --full               # 额外显示 CI 状态和 LLM 摘要
wt remove                    # 删除当前 worktree；已合并的分支一并删除
wt merge                     # squash/rebase/merge + 清理
```

常用组合：

```sh
wt switch -c -x claude feat          # 建 worktree 并启动 Claude Code
wt switch -x code -- '{{ worktree_path }}'   # 在 worktree 里打开 VS Code
wt switch pr:123                     # 直接切到 GitHub PR 的分支
```

分支参数还支持快捷方式：`^`（默认分支）、`-`（上一个 worktree）、`@`（当前）、
`pr:{N}` / `mr:{N}`。

## 4. 离线注意

- 本地 worktree 管理、切换、hooks 都不需要网络。
- LLM commit message、`wt list --full` 的远程 CI/PR 信息、`pr:`/`mr:` 快捷方式
  需要网络或对应的 CLI/API 凭据。
- `wt config shell install` 只修改本地 shell rc，不联网。

## 5. 升级与卸载

- 升级：用新版 awesome-skills 重新跑 `awesome-skills extras install worktrunk`。
- 先移除 shell 集成：`wt config shell uninstall`。
- 再删二进制：`awesome-skills extras uninstall worktrunk`。

完整命令：`wt --help`；文档：<https://worktrunk.dev>。
