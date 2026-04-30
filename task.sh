#!/usr/bin/env bash
# task - A simple git-based task manager.
# Dependencies: bash, git, jq
# Copyright (c) 2026 Ben O'Neill <ben@oneill.sh>. All rights reserved.
# Use of this source is goverend by the MIT license that can be found in the LICENSE file.

### CONFIGURATION ###
task_dir="$HOME/.local/share/tasks"

### COMMANDS ###

task_init() {
    git init "$task_dir"
    cp "$HOME/.local/share/tasks/template.json" "$task_dir/tasks.json"
    echo "Initialized task repository at $task_dir"
}

task_list() {

}
