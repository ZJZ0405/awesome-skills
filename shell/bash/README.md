# bash 环境安装器

这是 `awesome-skills` 的可选命令，用来把远程 Linux 上的 bash 配到接近 zsh 的
交互体验。它**不安装技能**，也不参与 `awesome-skills install`；技能安装器仍然
完全离线。

默认组合针对 VS Code 终端做了保守选择：

| 组件 | 作用 | 默认 |
| --- | --- | --- |
| `bash-completion` | 命令补全 | 是 |
| `fzf` | `Ctrl-R` 历史搜索、文件模糊查找 | 是 |
| `zoxide` | `z 目录名` 智能跳转 | 是 |
| `starship` | 跨 shell 提示符 | 是 |
| `ble.sh` | 语法高亮、自动建议、补全菜单 | 否，`--with-ble` 开启 |

`ble.sh` 会接管 bash 的行编辑，少数情况下和 VS Code 的 shell integration
冲突（命令装饰、cwd 检测失效）。默认不装，需要 zsh 式编辑体验时再加。

## 快速开始

```sh
# 先看计划，不落盘
./bin/awesome-skills bash --dry-run

# 安装默认组合
./bin/awesome-skills bash

# 想要语法高亮/自动建议
./bin/awesome-skills bash --with-ble

# 只写配置，不联网、不装包
./bin/awesome-skills bash --config-only

# 检查 / 卸载
./bin/awesome-skills bash --status
./bin/awesome-skills bash --uninstall
```

也支持包装器：

```sh
./install.sh --bash-env --dry-run
```

## 选项

| 选项 | 说明 |
| --- | --- |
| `--dry-run`, `-n` | 只打印动作，不修改任何文件 |
| `--config-only` | 只写 `~/.bashrc` 和 `starship.toml`，不联网 |
| `--no-system` | 跳过系统包管理器，适合自己管理软件包的机器 |
| `--with-ble` | 安装并启用 `ble.sh` |
| `--no-ble` | 明确关闭 `ble.sh`（默认） |
| `--status` | 显示当前配置和组件状态 |
| `--uninstall` | 移除受管理的 `.bashrc` 块和 starship 配置 |
| `--quiet`, `-q` | 只输出警告和错误 |

## 它改了什么

- `~/.bashrc`：在末尾追加一段由
  `# >>> awesome-skills bash >>>` / `# <<< awesome-skills bash <<<` 包围的
  配置。重跑会替换旧块，不会重复追加。
- 修改 `.bashrc` 前会备份到
  `~/.local/state/awesome-skills/bash/backups/<时间戳>-<pid>/`。
- `~/.config/starship.toml`：**只在文件不存在时**写入。已有配置原样保留。
- `~/.local/bin/starship`：从 GitHub Releases 下载的 starship 二进制。
- `~/.local/share/ble.sh` + `~/.local/share/blesh`：仅在 `--with-ble` 时。
- 系统包：`bash-completion`、`fzf`、`zoxide`、`git`、`curl`、`make`、`gawk`，
  通过 apt/dnf/yum/zypper/pacman/apk 安装。

`.bashrc` 块只做有条件的加载：某个命令不存在时自动跳过，不会让新终端报错。
块里包含：

- `PATH` 中加入 `~/.local/bin`
- bash-completion
- fzf 键绑定（优先 `fzf --bash`，旧版本回退到发行版的 key-bindings）
- zoxide
- starship
- 可选 ble.sh（必须是最后一段）

如果 `.bashrc` 是符号链接（例如 dotfiles 仓库），脚本会解析到真实文件再写入，
链接本身保持不变。

## 网络与安全

默认模式会联网：

1. 系统包管理器安装依赖；
2. 从 `github.com/starship/starship/releases` 下载当前架构的 starship；
3. `--with-ble` 时浅克隆 `github.com/akinomyoga/ble.sh` 并执行 `make install`。

脚本不会 `curl | sh`；starship 是下载压缩包后解压。服务器不能访问 GitHub 时，
可以跳过 starship，或按发行版方式手动安装。`--config-only` 完全不联网，适合
先审阅配置或离线机器。

升级/重跑：

```sh
./bin/awesome-skills bash              # 刷新受管理配置
./bin/awesome-skills bash --with-ble   # 切到完整组合
./bin/awesome-skills bash --no-ble     # 回到 VS Code 安全组合
```

## VS Code

- 不需要改登录 shell。保持 bash，VS Code 的
  `terminal.integrated.defaultProfile.linux` 用 `bash` 即可。
- VS Code 的 shell integration 原生支持 bash；默认组合不会干扰它。
- 如果加了 `--with-ble` 后发现命令装饰、cwd 检测失效，重跑
  `./bin/awesome-skills bash --no-ble`。
- 字体和图标在**本地** VS Code 设置：starship 的 Nerd Font 图标需要本地安装
  字体并在 `terminal.integrated.fontFamily` 指定；服务器装字体没用。
- 在 VS Code 终端里再跑 tmux，命令装饰可能失效，这是 tmux 挡住了 shell
  integration，不是配置问题。

## 无 sudo / 离线

没有 sudo 时，系统包会跳过，starship 仍会尝试装到 `~/.local/bin`；
`fzf`/`zoxide` 需要自行安装。也可以直接用：

```sh
./bin/awesome-skills bash --config-only
```

然后手动补：

```sh
# Debian/Ubuntu 示例
sudo apt install bash-completion fzf zoxide
```

完全离线时，`--config-only` 只写配置，不访问网络；相关命令不存在时，
`.bashrc` 块会自动跳过。

## 卸载

```sh
./bin/awesome-skills bash --uninstall
```

只移除受管理的 `.bashrc` 块和受管理的 `starship.toml`；系统包、starship 二进制
和 ble.sh 检出会保留，按需用包管理器或手动删除。卸载前同样会备份。

## 测试

```sh
sh tests/test-bash-env.sh
```

测试全程使用临时 `HOME`，只跑 `--config-only` / `--dry-run`，不联网。
