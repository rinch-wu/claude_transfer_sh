#!/bin/bash
# 01_export.sh - 在 Server A 运行
# 功能：打包配置、规则、插件，可选备份历史记录

set -e

BACKUP_DIR="$HOME/claude_migration_backup"
ARCHIVE_NAME="claude_config_backup.tar.gz"
INCLUDE_HISTORY=false

echo "🚀 开始导出 Claude Code 配置..."

# 解析参数
if [[ "$1" == "--include-history" ]]; then
    INCLUDE_HISTORY=true
    echo "⚠️  模式：包含历史记录 (注意：路径变更可能导致历史中的文件链接失效)"
fi

# 创建备份目录
rm -rf "$BACKUP_DIR"
mkdir -p "$BACKUP_DIR"

# 1. 复制核心配置 (与路径无关)
echo "📦 正在复制设置、规则和插件..."
cp ~/.claude/settings.json "$BACKUP_DIR/" 2>/dev/null || echo "⚠️ 未找到 settings.json，跳过"
cp -r ~/.claude/rules "$BACKUP_DIR/" 2>/dev/null || echo "⚠️ 未找到 rules 目录，跳过"
cp -r ~/.claude/skills "$BACKUP_DIR/" 2>/dev/null || echo "⚠️ 未找到 skills 目录，跳过"
cp -r ~/.claude/plugins "$BACKUP_DIR/" 2>/dev/null || echo "⚠️ 未找到 plugins 目录，跳过"

# 2. 处理历史记录
if [ "$INCLUDE_HISTORY" = true ]; then
    echo "📜 正在备份全局历史记录..."
    cp ~/.claude/history.jsonl "$BACKUP_DIR/" 2>/dev/null || echo "⚠️ 未找到 history.jsonl"
    
    # 警告：不推荐直接复制 projects 文件夹，因为绝对路径哈希会失效
    echo "💡 提示：已跳过 ~/.claude/projects/ 的复制，因为代码根目录已变更，直接复制会导致索引错误。"
    echo "   历史文本已保存，但文件链接需要在新的项目中重新建立。"
else
    echo "⏭️  跳过历史记录备份 (使用 --include-history 以包含)"
    # 创建一个空标记，防止导入脚本报错
    touch "$BACKUP_DIR/.history_skipped"
fi

# 3. 生成清单文件 (用于校验)
echo "📝 生成导出清单..."
cat > "$BACKUP_DIR/export_manifest.json" <<EOF
{
  "source_server": "$(hostname)",
  "export_date": "$(date -Iseconds)",
  "include_history": $INCLUDE_HISTORY,
  "old_home_dir": "$HOME",
  "items": [
    $(ls "$BACKUP_DIR" | grep -v "export_manifest.json" | grep -v ".tar.gz" | sed 's/^/    "&"/' | paste -sd ',' | sed 's/,/, /g')
  ]
}
EOF

# 4. 打包
echo "🗜️  正在压缩打包..."
cd ~
tar -czvf "$ARCHIVE_NAME" -C ~ claude_migration_backup

echo "✅ 导出完成!"
echo "📦 包位置: ~/$ARCHIVE_NAME"
echo ""
echo "👉 下一步操作:"
echo "   scp ~/$ARCHIVE_NAME user@serverB:~/claude_migration_backup.tar.gz"
