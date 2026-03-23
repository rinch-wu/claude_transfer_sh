# Claude Code CLI 跨服务器迁移工具

将 Claude Code CLI 从旧服务器迁移到新服务器，同时处理代码根目录路径变化的完整解决方案。

## 概述

本项目用于将 **Claude Code CLI** 从旧服务器 (Server A) 迁移到新服务器 (Server B)，专门解决代码根目录路径发生变化（如从 `/home/dev/project` 变为 `/opt/code/project`）导致的索引失效问题。

### 核心策略

| 操作 | 说明 |
|------|------|
| ✅ 迁移 | 全局配置、自定义规则 (`.clinerules`)、插件、技能、偏好设置 |
| ⚠️ 归档 | 历史对话文本（作为只读档案，文件链接可能失效） |
| 🔄 重建 | 新项目路径下的文件索引和会话状态 |

## 前置准备

在开始之前，请确保：

1. **Server A** 和 **Server B** 均已安装 `claude` CLI
2. **Server B** 上已至少运行过一次 `claude` 命令，以初始化 `~/.claude` 目录结构
3. 你有权限在两个服务器之间传输文件 (`scp` 或 `rsync`)

## 快速开始

### 第一步：在 Server A 导出数据

```bash
# 1. 赋予执行权限
chmod +x 01_export.sh

# 2. 执行导出（推荐：仅迁移配置）
./01_export.sh

# 或者包含历史记录（注意：历史中的文件链接在新路径下可能打不开）
./01_export.sh --include-history
```

这会在当前目录生成 `claude_config_backup.tar.gz`。

### 第二步：传输数据到 Server B

```bash
# 在 Server A 执行
scp claude_config_backup.tar.gz user@serverB:~/
```

### 第三步：在 Server B 导入配置

```bash
# 1. 赋予执行权限
chmod +x 02_import.sh

# 2. 执行导入
./02_import.sh claude_config_backup.tar.gz
```

### 第四步：重建项目索引

由于代码路径变化，必须让 Claude 重新扫描新位置的文件。

```bash
# 1. 赋予执行权限
chmod +x 03_reindex.sh

# 2. 执行重索引（交互模式）
./03_reindex.sh
```

**或者**直接指定项目路径：

```bash
./03_reindex.sh "/opt/code/my-project" "/opt/code/backend-service"
```

### 第五步：验证迁移

```bash
cd /opt/code/my-project
claude
```

**检查清单：**

1. **规则生效？** 输入 `/rules`，确认自定义规则已加载
2. **新索引？** 询问 "列出当前项目的主要文件"，确认能读取新路径下的文件
3. **历史可用？** 输入 `-r`，确认可以看到之前的会话列表

## 脚本说明

### 01_export.sh

在 **Server A** 运行。打包以下内容：

- `~/.claude/settings.json` - 用户偏好设置
- `~/.claude/rules/` - 自定义规则（.clinerules）
- `~/.claude/skills/` - 自定义技能
- `~/.claude/plugins/` - 插件
- `~/.claude/history.jsonl` - 对话历史（可选）

**不复制** `~/.claude/projects/` - 因为路径哈希会失效，必须重建。

### 02_import.sh

在 **Server B** 运行。执行以下操作：

1. 检查 `claude` CLI 是否已安装
2. 确保 `~/.claude` 目录已初始化
3. 解压并恢复配置
4. 智能合并 `rules`、`skills`、`plugins` 目录（不覆盖已存在的文件）
5. 追加历史记录（可选）

### 03_reindex.sh

在 **Server B** 运行。触发 Claude 重新扫描新项目目录：

- 验证目录是否为有效的项目根（检查 `.git`、`package.json` 等）
- 运行 `claude --help` 触发元数据读取
- 提示用户在每个项目中手动运行一次 `claude` 以完成索引

## 常见问题

### Q: 为什么不能直接复制 `~/.claude/projects` 文件夹？

因为 Claude 内部使用**绝对路径的哈希值**来标记项目。路径从 `/A/B` 变为 `/X/Y` 后，哈希值完全改变。直接复制会导致数据库中的路径指向不存在的文件，引发大量错误。本方案通过"丢弃旧索引，重建新索引"来彻底解决此问题。

### Q: 我的历史记录里的代码片段还能用吗？

历史记录的**文本内容**是保留的。但是，如果点击历史记录中生成的"文件链接"或让 Claude "编辑之前的文件"，它会因为找不到旧路径而失败。建议在重要任务上开启新会话。

### Q: 如果我有几十个项目的路径都变了怎么办？

在运行 `03_reindex.sh` 时，可以将所有新路径作为参数传入：

```bash
./03_reindex.sh "/path/proj1" "/path/proj2" "/path/proj3"
```

或者修改脚本中的 `PROJECT_DIRS` 数组进行批量处理。

### Q: 输入 `$HOME/projects` 作为项目路径不行吗？

**不行。** 这是一个常见误区：

1. **层级过深，无法识别项目根目录** - Claude 需要找到包含 `.git`、`package.json` 等的文件夹作为根
2. **路径哈希不匹配** - 父目录的哈希与子目录无关
3. **性能灾难** - 会尝试一次性索引所有子文件夹

详见 [#invalid-path-why]

## 目录结构

```
claude_transfer_sh/
├── 01_export.sh          # 导出脚本 (Server A)
├── 02_import.sh          # 导入脚本 (Server B)
├── 03_reindex.sh        # 重建索引脚本 (Server B)
├── README.md            # 本文档
└── docs/                # 额外文档
    ├── advanced.md      # 进阶用法
    └── troubleshooting.md # 故障排除
```

## 相关资源

- [Claude Code 官方文档](https://docs.anthropic.com/en/docs/claude-code/overview)
- [Claude Code 设置文件](https://docs.anthropic.com/en/docs/claude-code/settings)
- [.clinerules 自定义规则](https://docs.anthropic.com/en/docs/claude-code/core-concepts#clinerules)

## 许可证

MIT License