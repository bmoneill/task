#!/usr/bin/env bash
# task - A simple git-based task manager.
# Dependencies: bash, git, jq
# Copyright (c) 2026 Ben O'Neill <ben@oneill.sh>. All rights reserved.
# Use of this source is goverend by the MIT license that can be found in the LICENSE file.

### CONFIGURATION ###
task_dir="$HOME/.local/share/tasks"
if [[ ! -d "$task_dir" ]]; then
    mkdir -p "$task_dir"
fi
if [ -z "$EDITOR" ]; then
    EDITOR="nano"
fi

title_formatted=""
taskpath=""
taskstatuspath=""

### HELPERS ###
date_iso8601() {
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}
get_paths() {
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

### COMMANDS ###

task_init() {
    git init "$task_dir"
    cp "$HOME/.local/share/tasks/template.json" "$task_dir/tasks.json"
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

    $EDITOR $taskpath
}

task_edit() {
    local title="$1"
    get_paths
    if [[ ! -f "$taskpath" ]]; then
        echo "Task '$title' does not exist. Use 'task add \"$title\"' to create it."
        exit 1
    fi

    $EDITOR $taskpath
}

task_find() {
    local tags="$1"
    local supertasks="$2"
    local subtasks="$3"

    # grep supertags, subtags first since more specific

}

task_git() {

}

task_ls() {

}
