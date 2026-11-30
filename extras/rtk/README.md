# rtk 使用说明

rtk 是一个 **面向 LLM 的命令输出代理**：把 `git status`、测试、日志等命令的输出
压缩成更省 token 的形式，再交给 agent。安装器只放二进制：

```text
~/.local/bin/rtk
```

```sh
rtk --version    # rtk 1.2.1
```

## 1. 初始化 agent 配置（按需）

`rtk init` 会写入 agent 的指令文件/钩子，让 agent 自动优先调用 `rtk`。默认目标是
Claude Code，且默认写在**当前项目**里。

```sh
rtk init --global          # 写到全局 agent 配置，推荐
rtk init                   # 只对当前项目生效（在项目根目录执行）
rtk init --show            # 查看当前配置和已写入的位置
rtk init --uninstall       # 移除 rtk 写入的配置
```

其他 agent：

```sh
rtk init --agent cursor
rtk init --agent windsurf
rtk init --codex
rtk init --gemini
rtk init --opencode
rtk init --claude-md       # 旧模式：把完整说明注入 CLAUDE.md
rtk init --hook-only       # 只装钩子，不写 RTK.md
```

> 这些命令会改 agent 配置。`awesome-skills extras install` 不会自动执行，确认后再跑。

## 2. 日常用法

```sh
rtk git status             # git 输出的紧凑版
rtk git diff
rtk ls                     # 目录列表，省 token
rtk rg 'pattern'           # ripgrep 结果按文件分组、截断
rtk read src/main.rs       # 带过滤的文件读取
rtk test cargo test        # 只显示失败/关键行
rtk err make               # 只显示 stderr/警告
rtk summary <command>      # 跑命令并给 2 行摘要
rtk json file.json         # JSON 压缩（--keys-only 只看键）
rtk deps                   # 依赖摘要
```

不支持的子命令可以直接透传：

```sh
rtk run -- npm run build   # 直接执行，不过滤
rtk bypass <command>       # 执行但不压缩，仍记录用量
```

## 3. 查看省了多少

```sh
rtk gain                   # 累计节省统计
rtk gain -g                # 每日 ASCII 图
rtk gain -p                # 只看当前项目
rtk gain --history         # 最近命令历史
rtk discover               # 从 Claude Code 历史里找漏掉的节省机会
rtk session                # 各 Claude Code 会话的采用情况
```

## 4. 升级与卸载

- 升级：用新版 awesome-skills 重新跑 `awesome-skills extras install rtk`，旧的
  `rtk` 会进备份。
- 卸载二进制：`awesome-skills extras uninstall rtk`（只删本工具装的文件）。
- 卸载 agent 配置：先 `rtk init --uninstall`，再删二进制。

完整命令列表：`rtk --help`。
