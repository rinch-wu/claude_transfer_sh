# 故障排除

## 常见问题

### 1. 脚本执行失败

**症状**: 执行脚本时出现 `permission denied` 或语法错误

**解决方案**:
```bash
# 添加执行权限
chmod +x 01_export.sh 02_import.sh 03_reindex.sh

# 检查脚本语法
bash -n 01_export.sh
```

### 2. 找不到 claude 命令

**症状**: `which claude` 返回空

**解决方案**:
```bash
# 确认已安装 Claude Code CLI
npm list -g @anthropic-ai/claude

# 如果未安装，请先安装
npm install -g @anthropic-ai/claude

# 验证安装
claude --version
```

### 3. 导入后设置不生效

**症状**: 修改了设置但没有效果

**解决方案**:
```bash
# 检查 settings.json 位置
ls -la ~/.claude/settings.json

# 检查语法是否正确
cat ~/.claude/settings.json | python3 -m json.tool > /dev/null && echo "JSON 语法正确"

# 重启 Claude 会话
# 1. 退出当前会话
# 2. 删除 ~/.claude/projects 中的当前项目缓存
# 3. 重新进入项目目录
cd /your/project
claude
```

### 4. 项目索引失败

**症状**: `claude` 无法识别项目文件，或提示找不到文件

**原因**: 项目路径与之前不同，需要重建索引

**解决方案**:
```bash
# 方法 1: 使用重索引脚本
chmod +x 03_reindex.sh
./03_reindex.sh "/你的新项目路径"

# 方法 2: 手动触发
cd /你的新项目路径
claude --help

# 方法 3: 删除旧索引后重建
rm -rf ~/.claude/projects/你的旧项目ID
cd /你的新项目路径
claude
```

### 5. 历史记录中的文件链接失效

**症状**: 点击历史记录中的文件链接提示找不到文件

**原因**: 旧路径已不存在

**解决方案**:
1. 开启新会话
2. 手动打开文件或使用相对路径
3. 可以在新会话中重新运行之前的命令（部分命令会被保存）

### 6. 规则 (.clinerules) 不生效

**症状**: 创建了规则但 Claude 没有应用

**检查步骤**:
```bash
# 1. 确认规则文件存在
ls -la ~/.claude/rules/

# 2. 确认规则文件名格式正确（应为 .md 或 .txt）
# 规则可以是:
# - agents.md
# - coding-style.md
# - 项目名.md

# 3. 在 Claude 中输入 /rules 查看加载的规则
/rules

# 4. 检查规则内容是否有语法错误
cat ~/.claude/rules/你的规则.md
```

### 7. 技能 (Skills) 不显示

**症状**: 创建了技能但在 `/skills` 中看不到

**检查步骤**:
```bash
# 1. 确认技能文件位置
ls -la ~/.claude/skills/

# 2. 技能文件格式应为 .md
# 例如: my-skill.md

# 3. 检查技能文件是否包含正确的标题
head -5 ~/.claude/skills/你的技能.md
```

### 8. 权限问题

**症状**: `Operation not permitted` 或 `EACCES`

**解决方案**:
```bash
# 检查 ~/.claude 目录权限
ls -la ~ | grep .claude

# 修复权限
chmod 700 ~/.claude
chmod -R 600 ~/.claude/*
```

### 9. 磁盘空间不足

**症状**: 压缩或解压时提示 `No space left on device`

**解决方案**:
```bash
# 清理临时文件
rm -rf /tmp/claude_*

# 清理旧备份
rm -rf ~/claude_migration_backup
rm -rf ~/claude_restore_temp

# 清理 Claude 缓存
rm -rf ~/.claude/cache/
```

### 10. 网络传输问题

**症状**: `scp` 传输失败或超时

**解决方案**:
```bash
# 使用 rsync 替代（支持断点续传）
rsync -avz --progress claude_config_backup.tar.gz user@serverB:~/

# 或使用 scp 带压缩
scp -C claude_config_backup.tar.gz user@serverB:~/
```

## 调试模式

如果遇到问题，可以启用调试模式：

```bash
# 在脚本开头添加
set -x

# 或者运行时添加
bash -x 01_export.sh
```

## 获取帮助

如果以上方法都无法解决问题：

1. 检查 [GitHub Issues](https://github.com/your-repo/claude_transfer_sh/issues)
2. 查看 [Claude Code 文档](https://docs.anthropic.com/en/docs/claude-code/overview)
3. 在 Claude Code 中运行 `/help` 获取帮助