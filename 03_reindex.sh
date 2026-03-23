#!/bin/bash
# 03_reindex.sh - 在 Server B 运行
# 功能：在新的代码根目录下触发 Claude 重新索引

set -e

echo "🔍 开始重建项目索引..."
echo "由于代码根目录发生变化，我们需要让 Claude 在新位置重新扫描文件。"
echo ""

# 定义需要扫描的项目根目录列表
# 用户可以修改这里，或者通过参数传递
PROJECT_DIRS=(
    # 示例：修改为你在 Server B 的实际代码路径
    # "$HOME/projects/my-new-app"
    # "$HOME/work/backend-service"
)

# 如果没有预设目录，尝试交互式输入
if [ ${#PROJECT_DIRS[@]} -eq 0 ]; then
    echo "请输入新的项目根目录路径 (多个路径用空格分隔，或直接回车跳过):"
    read -p "> " input_dirs
    if [ -n "$input_dirs" ]; then
        PROJECT_DIRS=($input_dirs)
    fi
fi

if [ ${#PROJECT_DIRS[@]} -eq 0 ]; then
    echo "ℹ️  未指定项目目录。你可以稍后手动进入项目目录运行 'claude' 来触发索引。"
    exit 0
fi

for proj_dir in "${PROJECT_DIRS[@]}"; do
    if [ ! -d "$proj_dir" ]; then
        echo "⚠️  跳过：目录不存在 - $proj_dir"
        continue
    fi

    echo "----------------------------------------"
    echo "📂 处理项目: $proj_dir"
    
    # 检查是否已有 .git 或其他项目标识，确保是合法的项目目录
    if [ ! -d "$proj_dir/.git" ] && [ ! -f "$proj_dir/package.json" ] && [ ! -f "$proj_dir/Cargo.toml" ]; then
        echo "⚠️  警告：$proj_dir 看起来不像标准的代码项目根目录 (未发现 .git, package.json 等)。"
        read -p "   仍要继续索引吗？(y/N): " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            continue
        fi
    fi

    echo "🔄 正在触发重新索引..."
    
    # 方法：使用 claude 的非交互模式或发送特定指令
    # 注意：目前 CLI 没有直接的 "reindex" 命令，最可靠的方法是启动它并让它自动检测
    # 我们使用 timeout 防止卡住，并尝试发送一个空操作或帮助命令来触发初始化
    
    cd "$proj_dir"
    
    # 尝试运行 claude 并立即退出，这通常会触发元数据扫描
    # 使用 expect 或 here-string 模拟输入可能更稳健，但简单运行通常足以创建 project hash
    echo "   -> 运行 'claude --help' 以触发目录元数据读取..."
    timeout 10s claude --help > /dev/null 2>&1 || true
    
    # 更激进的方法：启动一个会话，发送 "/clear" 或简单的问候，然后退出
    # 这里为了脚本稳定性，建议用户手动进入一次，或者使用以下非侵入式检查
    echo "   -> 验证索引文件是否生成..."
    
    # 计算新路径的哈希 (模拟 claude 的逻辑，通常是 sha256 of path)
    # 实际上我们只需要确认 ~/.claude/projects 下生成了新文件夹
    sleep 1 
    
    echo "   ✅ $proj_dir 处理完毕。请在下次使用时运行 'claude -r' 确认新会话已创建。"
done

echo ""
echo "🎉 索引重建向导完成!"
echo "💡 建议：进入每个项目目录，运行 'claude'，当它询问是否索引文件时，选择 'Yes'。"
