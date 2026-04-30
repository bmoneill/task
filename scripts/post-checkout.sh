#!/bin/bash
# .git/hooks/post-checkout
# Regenerates task indexes after checkout/branch switch
# This maintains cached task metadata for fast queries without Git conflicts

set -euo pipefail

# Configuration
TASK_DIR="${GIT_WORK_TREE:-.}"
INDEX_FILE="$TASK_DIR/.taskindex"
TAGS_CACHE="$TASK_DIR/.git/tags.cache"
DEPS_CACHE="$TASK_DIR/.git/deps.cache"
LOCK_FILE="$TASK_DIR/.git/.task-index-lock"

log_info() {
    echo "[task-index] $1" >&2
}

log_error() {
    echo "[task-index] ERROR: $1" >&2
}

# Check if any task files changed (performance optimization)
if git diff-tree --quiet --name-only HEAD@{1} HEAD -- '*.toml' '*.md' 2>/dev/null; then
    log_info "No task changes detected, skipping index regeneration"
    exit 0
fi

log_info "Regenerating task indexes..."

# Regenerate lightweight task index
regenerate_task_index() {
    local temp_index="${INDEX_FILE}.tmp"

    # Find all .toml files and extract metadata
    find "$TASK_DIR/tasks" -name "*.toml" -type f 2>/dev/null | while read -r toml_file; do
        local task_id=$(basename "$toml_file" .toml)

        # Extract key fields using grep (faster than parsing TOML)
        local title=$(grep -m1 '^title = ' "$toml_file" | sed 's/title = "\(.*\)"/\1/' || echo "Untitled")
        local status=$(grep -m1 '^status = ' "$toml_file" | sed 's/status = "\(.*\)"/\1/' || echo "open")
        local created_at=$(grep -m1 '^created_at = ' "$toml_file" | sed 's/created_at = "\(.*\)"/\1/' || echo "")

        # Output as JSON Line for fast queries
        printf '{"id":"%s","title":"%s","status":"%s","created_at":"%s"}\n' \
            "$task_id" "$title" "$status" "$created_at"
    done > "$temp_index"

    # Atomic swap
    mv "$temp_index" "$INDEX_FILE"
    log_info "Task index regenerated: $(wc -l < "$INDEX_FILE") tasks"
}

# Regenerate tag cache
regenerate_tag_cache() {
    local temp_cache="${TAGS_CACHE}.tmp"

    # Aggregate all unique tags from task TOML files
    grep -h '^tags = ' "$TASK_DIR/tasks"/*.toml 2>/dev/null | \
        sed 's/tags = \[//' | sed 's/\]//' | \
        tr ',' '\n' | \
        sed 's/^ *"\(.*\)" *$/\1/' | \
        sort -u > "$temp_cache"

    mv "$temp_cache" "$TAGS_CACHE"
    log_info "Tag cache regenerated: $(wc -l < "$TAGS_CACHE") unique tags"
}

# Regenerate dependency graph cache (for fast traversal)
regenerate_deps_cache() {
    local temp_cache="${DEPS_CACHE}.tmp"

    # Build adjacency list for task dependencies
    find "$TASK_DIR/tasks" -name "*.toml" -type f 2>/dev/null | while read -r toml_file; do
        local task_id=$(basename "$toml_file" .toml)

        # Extract subtasks and supertasks
        local subtasks=$(grep -m1 '^subtasks = ' "$toml_file" | \
            sed 's/subtasks = \[//' | sed 's/\]//' | \
            sed 's/^ *"\(.*\)" *$/\1/' | tr ',' '\n' | tr -d ' "' | tr '\n' ',' | sed 's/,$//')

        local supertasks=$(grep -m1 '^supertasks = ' "$toml_file" | \
            sed 's/supertasks = \[//' | sed 's/\]//' | \
            sed 's/^ *"\(.*\)" *$/\1/' | tr ',' '\n' | tr -d ' "' | tr '\n' ',' | sed 's/,$//')

        printf '{"id":"%s","subtasks":[%s],"supertasks":[%s]}\n' \
            "$task_id" "$subtasks" "$supertasks"
    done > "$temp_cache"

    mv "$temp_cache" "$DEPS_CACHE"
    log_info "Dependency cache regenerated"
}

# Execute regeneration with error handling
if ! regenerate_task_index; then
    log_error "Failed to regenerate task index"
fi

if ! regenerate_tag_cache; then
    log_error "Failed to regenerate tag cache (may not be critical)"
fi

if ! regenerate_deps_cache; then
    log_error "Failed to regenerate dependency cache (may not be critical)"
fi

log_info "Index regeneration complete"
exit 0
