#!/bin/bash
# =============================================================================
# 02_import.sh - Claude Code 配置导入脚本
#
# 用途: 在 Server B（新服务器）导入 Claude Code 配置
# 用法: ./02_import.sh <backup_file>
#
# 功能:
#   - 恢复用户设置
#   - 合并规则、技能、插件目录
#   - 追加历史记录（可选）
# =============================================================================

set -euo pipefail

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# 打印带颜色的消息
print_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $*"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $*"; }
print_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# 变量
ARCHIVE_NAME="${1:-claude_config_backup.tar.gz}"
RESTORE_DIR="$HOME/claude_restore_temp"
CLAUDE_DIR="$HOME/.claude"

# 显示帮助
if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    echo "用法: $0 <backup_file>"
    echo ""
    echo "参数:"
    echo "  backup_file    备份文件名（默认: claude_config_backup.tar.gz）"
    exit 0
fi

print_info "开始导入 Claude Code 配置到 $(hostname)..."
print_info "备份文件: $ARCHIVE_NAME"

# 1. 检查备份文件
if [ ! -f "$ARCHIVE_NAME" ]; then
    print_error "找不到备份文件: $ARCHIVE_NAME"
    print_error "请确保已从 Server A 传输文件"
    exit 1
fi

# 2. 检查 claude 命令
print_info "检查 Claude Code CLI..."
if ! command -v claude &> /dev/null; then
    print_error "未检测到 'claude' 命令"
    print_error "请先安装 Claude Code CLI: npm install -g @anthropic-ai/claude"
    exit 1
fi
print_success "claude CLI 已安装"

# 3. 初始化 ~/.claude 目录
print_info "初始化 Claude 目录..."
if [ ! -d "$CLAUDE_DIR" ]; then
    print_warning "首次运行检测：~/.claude 不存在"
    print_info "尝试运行 claude 初始化..."

    # 尝试触发初始化
    timeout 5s claude --help > /dev/null 2>&1 || true

    if [ ! -d "$CLAUDE_DIR" ]; then
        print_error "无法自动初始化 ~/.claude"
        print_error "请手动运行一次 'claude' 然后退出，再重试此脚本"
        exit 1
    fi
fi
print_success "Claude 目录已就绪"

# 4. 解压备份
print_info "解压备份文件..."
rm -rf "$RESTORE_DIR"
mkdir -p "$RESTORE_DIR"

# 解压到临时目录，然后验证
TEMP_EXTRACT="$HOME/claude_migration_backup_test_$$"
mkdir -p "$TEMP_EXTRACT"

if ! tar -xzf "$ARCHIVE_NAME" -C "$TEMP_EXTRACT" 2>&1; then
    print_error "备份文件解压失败"
    rm -rf "$TEMP_EXTRACT"
    exit 1
fi

# 验证解压结果
if [ -d "$TEMP_EXTRACT/claude_migration_backup" ]; then
    # 移动文件到临时目录
    mv "$TEMP_EXTRACT/claude_migration_backup"/* "$RESTORE_DIR/" 2>/dev/null || true
    rm -rf "$TEMP_EXTRACT"
else
    print_error "备份文件格式不正确：未找到 claude_migration_backup 目录"
    rm -rf "$TEMP_EXTRACT"
    exit 1
fi

print_success "解压完成"

# 5. 恢复设置
print_info "恢复配置文件..."

# 5.1 Settings
if [ -f "$RESTORE_DIR/settings.json" ]; then
    # 备份旧设置
    if [ -f "$CLAUDE_DIR/settings.json" ]; then
        cp "$CLAUDE_DIR/settings.json" "$CLAUDE_DIR/settings.json.bak_$(date +%F)"
        print_info "已备份原有 settings.json"
    fi

    # 验证 JSON 语法
    if python3 -m json.tool "$RESTORE_DIR/settings.json" > /dev/null 2>&1; then
        cp "$RESTORE_DIR/settings.json" "$CLAUDE_DIR/"
        print_success "settings.json"
    else
        print_warning "settings.json 格式有误，跳过"
    fi
else
    print_warning "未找到 settings.json"
fi

# 5.2 Rules (智能合并)
print_info "合并规则目录..."
if [ -d "$RESTORE_DIR/rules" ]; then
    mkdir -p "$CLAUDE_DIR/rules"
    # 只复制不存在的文件
    for file in "$RESTORE_DIR/rules"/*; do
        if [ -f "$file" ]; then
            filename=$(basename "$file")
            if [ ! -f "$CLAUDE_DIR/rules/$filename" ]; then
                cp "$file" "$CLAUDE_DIR/rules/"
                print_info "  + $filename"
            else
                print_info "  = $filename (已存在，跳过)"
            fi
        fi
    done
    print_success "rules/ 合并完成"
else
    print_warning "未找到 rules 目录"
fi

# 5.3 Skills
print_info "恢复技能目录..."
if [ -d "$RESTORE_DIR/skills" ]; then
    mkdir -p "$CLAUDE_DIR/skills"
    cp -rn "$RESTORE_DIR/skills/"* "$CLAUDE_DIR/skills/" 2>/dev/null || true
    SKILL_COUNT=$(ls -1 "$CLAUDE_DIR/skills" | wc -l)
    print_success "skills/ ($SKILL_COUNT 个技能)"
else
    print_warning "未找到 skills 目录"
fi

# 5.4 Plugins
print_info "恢复插件目录..."
if [ -d "$RESTORE_DIR/plugins" ]; then
    mkdir -p "$CLAUDE_DIR/plugins"
    cp -rn "$RESTORE_DIR/plugins/"* "$CLAUDE_DIR/plugins/" 2>/dev/null || true
    PLUGIN_COUNT=$(ls -1 "$CLAUDE_DIR/plugins" 2>/dev/null | wc -l)
    print_success "plugins/ ($PLUGIN_COUNT 个插件)"
else
    print_warning "未找到 plugins 目录"
fi

# 5.5 History
if [ -f "$RESTORE_DIR/history.jsonl" ]; then
    print_info "追加历史记录..."
    cat "$RESTORE_DIR/history.jsonl" >> "$CLAUDE_DIR/history.jsonl"
    print_success "history.jsonl"
    print_warning "注意：由于代码路径变更，历史中的文件链接可能失效"
elif [ -f "$RESTORE_DIR/.history_skipped" ]; then
    print_info "跳过历史记录（源端未包含）"
fi

# 6. 清理临时文件
rm -rf "$RESTORE_DIR"

# 输出结果
echo ""
print_success "配置导入完成!"
echo ""
print_warning "重要提示：代码根目录已变更!"
echo "  旧的 Project Index (缓存) 需要重建索引"
echo ""
echo "下一步操作:"
echo "  1. 运行重索引脚本:"
echo "     chmod +x 03_reindex.sh"
echo "     ./03_reindex.sh"
echo ""
echo "  2. 或者直接指定项目路径:"
echo "     ./03_reindex.sh \"/你的新项目路径\""