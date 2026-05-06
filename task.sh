#!/usr/bin/env bash
# task - A simple git-based task manager.
# Dependencies: bash, git, jq
# Copyright (c) 2026 Ben O'Neill <ben@oneill.sh>. All rights reserved.
# Use of this source is goverend by the MIT license that can be found in the LICENSE file.

#####################
### CONFIGURATION ###
#####################

task_dir="$HOME/.local/share/tasks"
active_dir="$task_dir/active"
archive_dir="$task_dir/archive"
tasks_json="$task_dir/tasks.json"
tags_json="$task_dir/tags.json"

if [[ ! -d "$task_dir" ]]; then
    mkdir -p "$task_dir"
fi
if [ -z "$EDITOR" ]; then
    EDITOR="nano"
fi

title_formatted=""
taskpath=""
taskstatuspath=""

###############
### HELPERS ###
###############

add_to_db() {
    # Add a task to the tasks.json database
    local title="$1"
    local status="$2"
    local created_at="$3"
    local updated_at="$4"
    local tags="$5"
    local supertasks="$6"
    local subtasks="$7"

    jq -n --arg title "$title" --arg status "$status" --arg created_at "$created_at" --arg updated_at "$updated_at" --arg tags "$tags" --arg supertasks "$supertasks" --arg subtasks "$subtasks" '{
        title: $title,
        status: $status,
        created_at: $created_at,
        updated_at: $updated_at,
        tags: ($tags | split(",") | map(select(length > 0))),
        supertasks: ($supertasks | split(",") | map(select(length > 0))),
        subtasks: ($subtasks | split(",") | map(select(length > 0)))
    }' | jq -s '.[0] + .[1]' - "$tasks_json" > "$task_dir/tasks.tmp.json" && mv "$task_dir/tasks.tmp.json" "$tasks_json"
}

add_to_csv() {
    # Add non-existing entries to a comma-separated list
    local line_number="$1"
    local to_add="$2"

    local line_name=$(sed -n "${line_number}p" "$taskstatuspath" | cut -d: -f1)

    # TODO finish generalization
    sed -n "${line_number}p;s/.*: //" "$taskstatuspath" | tr -d '\n' > "$task_dir/current_tags.tmp"
    for item in $(echo "$to_add" | tr ',' '\n'); do
        if ! grep -q "^${item}$" "$task_dir/current_tags.tmp"; then
            if [[ -s "$task_dir/current_tags.tmp" ]]; then
                echo -n "," >> "$task_dir/current_tags.tmp"
            fi
            echo "$item" >> "$task_dir/current_tags.tmp"
        fi
    done

    sed -i "5s/.*/Tags: $(cat "$task_dir/current_tags.tmp")/" "$taskstatuspath"
    rm "$task_dir/current_tags.tmp"
}

commit() {
    # Commit changes to the git repository with a message
    local message="$1"
    (cd "$task_dir" && git add . && git commit -m "$message")
}


date_iso8601() {
    # Return the current date in ISO 8601 format (UTC)
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

get_paths() {
    # get paths and formatted title for a given task title
    title_formatted="${title// /_}"
    if [[ $title == [a-m]* ]]; then
        taskpath="$task_dir/tasks/a-m/$title_formatted.md"
        taskstatuspath="$task_dir/tasks/a-m/$title_formatted.status"
    else
        taskpath="$task_dir/tasks/n-z/$title_formatted.md"
        taskstatuspath="$task_dir/tasks/n-z/$title_formatted.status"
    fi
}

grep_line_unordered() {
    # grep from a specific line in task status files, matching
    # a comma separated list, where the line contains the
    # same items but in any order

    local line="$1"
}

list_titles() {
    find . -type f -name "*.md" | sed 's/.md//;s/_/ /g'
}

relationship_add() {
    # Add a supertask/subtask relationship between two tasks
}

relationship_remove() {
    # Remove a supertask/subtask relationship between two tasks
}

################
### COMMANDS ###
################

task_init() {
    git init "$task_dir"
    echo "tasks.json" > "$task_dir/.gitignore"
    echo "#!/bin/bash\n\ntask sync" > "$task_dir/.git/hooks/post-checkout"
    chmod +x "$task_dir/.git/hooks/post-checkout"
    echo "Initialized task repository at $task_dir"
}

task_add() {
    local title="$1"
    local tags="$2"
    local supertasks="$3"
    local subtasks="$4"
    local time="$(date_iso8601)"

    get_paths

    if [[ -f "$taskpath" ]]; then
        echo "Task '$title' already exists. Use 'task edit \"$title\"' to modify it."
        exit 1
    fi

    echo "# $title\n\n" > "$taskpath"
    echo "$title\nopen\n$time\n$time\n$tags\n$supertasks\n$subtasks"

    add_to_db "$title" "open" "$time" "$time" "$tags" "$supertasks" "$subtasks"

    $EDITOR $taskpath
    commit "Add task '$title'"
}

task_refresh() {
    if [[ ! -f "$tasks_json" ]]; then
        echo "[]" > "$task_dir/tasks.json"
    fi

    for task_file in "$task_dir"/active/*/*.md; do
        add_to_db "$(basename "$task_file" .md | sed 's/_/ /')" "open" "$(date_iso8601)" "$(date_iso8601)" "" "" ""
    done
}

task_edit() {
    local title="$1"
    get_paths
    if [[ ! -f "$taskpath" ]]; then
        echo "Task '$title' does not exist. Use 'task add \"$title\"' to create it."
        exit 1
    fi

    $EDITOR $taskpath
    commit "Edit task '$title'"
}

task_find() {
    local tags="$1"
    local supertasks="$2"
    local subtasks="$3"

    jq -r --arg tags "$tags" --arg supertasks "$supertasks" --arg subtasks "$subtasks" '
        .[] | select(
            (if $tags != "" then (.tags | index($tags)) else true end) and
            (if $supertasks != "" then (.supertasks | index($supertasks)) else true end) and
            (if $subtasks != "" then (.subtasks | index($subtasks)) else true end)
        ) | .title' "$task_dir/tasks.json"
}

task_git() {
    cd "$task_dir" && git "$@"
}

task_ls() {
    jq -r '.[].title' "$tasks_json"
}

task_lsold() {
    cd "$archive_dir" && find . -type f -name "*.md" | sed 's/.md//;s/_/ /g'
}

task_lstag() {
    local tag="$1"
    jq -r --arg tag "$tag" '.[] | select(.tags | index($tag)) | .title' "$task_dir/tasks.json"
}

task_lstags() {
    jq -r '.[].name' "$tags_json"
}

task_rm() {
    local title="$1"
    get_paths
    if [[ ! -f "$taskpath" ]]; then
        echo "Task '$title' does not exist."
        exit 1
    fi

    rm "$taskpath"
    rm "$taskstatuspath"

    jq --arg title "$title" 'del(.[] | select(.title == $title))' "$tasks_json" > "$task_dir/tasks.tmp.json" && mv "$task_dir/tasks.tmp.json" "$tasks_json"

    commit "Remove task '$title'"
}

task_show() {
    local title="$1"
    get_paths
    if [[ ! -f "$taskpath" ]]; then
        echo "Task '$title' does not exist."
        exit 1
    fi

    cat "$taskstatuspath"
    cat "$taskpath"
}

task_sync() {
    # TODO
}

task_update_title() {
    local old_title="$1"
    local new_title="$2"
    get_paths
    if [[ ! -f "$taskpath" ]]; then
        echo "Task '$old_title' does not exist."
        exit 1
    fi

    mv "$taskpath" "${taskpath%/*}/$(echo "$new_title" | sed 's/ /_/g').md"
    mv "$taskstatuspath" "${taskstatuspath%/*}/$(echo "$new_title" | sed 's/ /_/g').status"

    jq --arg old_title "$old_title" --arg new_title "$new_title" '(.[] | select(.title == $old_title) | .title) = $new_title' "$tasks_json" > "$task_dir/tasks.tmp.json" && mv "$task_dir/tasks.tmp.json" "$tasks_json"

    commit "Update task title from '$old_title' to '$new_title'"
}

task_update_status() {
    local title="$1"
    local new_status="$2"
    get_paths
    if [[ ! -f "$taskpath" ]]; then
        echo "Task '$title' does not exist."
        exit 1
    fi

    if [[ "$new_status" = "closed" ]]; then
        mv "$taskpath" "${archive_dir}/${taskpath#$active_dir/}"
        mv "$taskstatuspath" "${archive_dir}/${taskstatuspath#$active_dir/}"
        jq --arg title "$title" 'del(.[] | select(.title == $title))' "$tasks_json" > "$task_dir/tasks.tmp.json" && mv "$task_dir/tasks.tmp.json" "$tasks_json"
        commit "Close and archive task '$title'"
    else
        echo "$title\n$new_status\n$(date_iso8601)\n$(date_iso8601)" > "$taskstatuspath"
        jq --arg title "$title" --arg new_status "$new_status" '(.[] | select(.title == $title) | .status) = $new_status' "$tasks_json" > "$task_dir/tasks.tmp.json" && mv "$task_dir/tasks.tmp.json" "$tasks_json"
        commit "Update task '$title' status to '$new_status'"
    fi
}

task_update_tags_add() {
    local tags="$1"
    local title="$2"

    sed -n '5p;s/.*: //' "$taskstatuspath" | tr -d '\n' > "$task_dir/current_tags.tmp"
    for tag in $(echo "$tags" | tr ',' '\n'); do
        if ! grep -q "^$tag$" "$task_dir/current_tags.tmp"; then
            if [[ -s "$task_dir/current_tags.tmp" ]]; then
                echo -n "," >> "$task_dir/current_tags.tmp"
            fi
            echo "$tag" >> "$task_dir/current_tags.tmp"
        fi
    done

    sed -i "5s/.*/Tags: $(cat "$task_dir/current_tags.tmp")/" "$taskstatuspath"
    rm "$task_dir/current_tags.tmp"

    jq --arg title "$title" --arg tags "$tags" '(.[] | select(.title == $title) | .tags) += ($tags | split(",") | map(select(length > 0)))' "$tasks_json" > "$task_dir/tasks.tmp.json" && mv "$task_dir/tasks.tmp.json" "$tasks_json"
    commit "Add tags '$tags' to task '$title'"
}

task_update_tags_remove() {
    local tags="$1"
    local title="$2"

    sed -n '5p;s/.*: //' "$taskstatuspath" | tr -d '\n' > "$task_dir/current_tags.tmp"
    for tag in $(echo "$tags" | tr ',' '\n'); do
        sed -i "s/$tag//g" "$task_dir/current_tags.tmp"
    done

    sed -i 's/,,/,/g;s/^,//;s/,$//' "$task_dir/current_tags.tmp"
    sed -i "5s/.*/Tags: $(cat "$task_dir/current_tags.tmp")/" "$taskstatuspath"
    rm "$task_dir/current_tags.tmp"
}

task_update_supertasks_add() {
    local tasks="$1"
    local title="$2"

    sed -n '6p;s/.*: //' "$taskstatuspath" | tr -d '\n' > "$task_dir/current_supertasks.tmp"

    for task in $(echo "$tasks" | tr ',' '\n'); do
        if ! grep -q "^$task$" "$task_dir/current_supertasks.tmp"; then
            if [[ -s "$task_dir/current_supertasks.tmp" ]]; then
                echo -n "," >> "$task_dir/current_supertasks.tmp"
            fi
            echo "$task" >> "$task_dir/current_supertasks.tmp"
        fi
    done

    sed -i "6s/.*/Supertasks: $(cat "$task_dir/current_supertasks.tmp")/" "$taskstatuspath"
    rm "$task_dir/current_supertasks.tmp"
}

task_update_supertasks_remove() {
    # TODO
}

task_update_subtasks_add() {
    local tasks="$1"
    local title="$2"

    sed -n '6p;s/.*: //' "$taskstatuspath" | tr -d '\n' > "$task_dir/current_supertasks.tmp"

    for task in $(echo "$tasks" | tr ',' '\n'); do
        if ! grep -q "^$task$" "$task_dir/current_supertasks.tmp"; then
            if [[ -s "$task_dir/current_supertasks.tmp" ]]; then
                echo -n "," >> "$task_dir/current_supertasks.tmp"
            fi
            echo "$task" >> "$task_dir/current_supertasks.tmp"
        fi
    done

    sed -i "6s/.*/Supertasks: $(cat "$task_dir/current_supertasks.tmp")/" "$taskstatuspath"
    rm "$task_dir/current_supertasks.tmp"
}

task_update_subtasks_remove() {
    # TODO
}

##################
### MAIN LOGIC ###
##################

# TODO
