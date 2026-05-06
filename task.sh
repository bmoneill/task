#!/usr/bin/env bash
# task - A simple git-based task manager.
# Dependencies: bash, git, jq
# Copyright (c) 2026 Ben O'Neill <ben@oneill.sh>. All rights reserved.
# Use of this source is goverend by the MIT license that can be found in the LICENSE file.

#####################
### CONFIGURATION ###
#####################

### Paths ###

if [[ -z "$TASK_DIR" ]]; then
    # Repository path
    TASK_DIR="$HOME/.local/share/tasks"
fi

if [[ -z "$TASK_ACTIVE_DIR" ]]; then
    # Active tasks directory
    TASK_ACTIVE_DIR="$TASK_DIR/active"
fi

if [[ -z "$TASK_ARCHIVE_DIR" ]]; then
    # Archived tasks directory
    TASK_ARCHIVE_DIR="$TASK_DIR/archive"
fi

if [[ -z "$TASK_TASKS_JSON" ]]; then
    # Tasks JSON database
    TASK_TASKS_JSON="$TASK_DIR/.tasks.json"
fi

if [[ -z "$TASK_TAGS_JSON" ]]; then
    # Tags JSON database
    TASK_TAGS_JSON="$TASK_DIR/.tags.json"
fi

### Other settings ###

# "Closed" status name: When a task's status matches this string, it will be moved to the archive
# directory and removed from the active tasks list.
CLOSED_STATUS="closed"

# Editor to use if $EDITOR is not set in the environment.
DEFAULT_EDITOR="nano"


########################## WARNING!!! ################################
# Most users should not need to modify anything below this line.
# Do so at your own risk.
######################################################################

###############
### GLOBALS ###
###############

# Formatted title for file paths, used by multiple functions, set by get_paths()
TITLE_FORMATTED=""

# Current task path, used by multiple functions, set by get_paths()
TASKPATH=""

# Current task status path, used by multiple functions, set by get_paths()
TASKSTATUSPATH=""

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

    if [[ -z "$title" ]] || [[ -z "$status" ]] || [[ -z "$created_at" ]] || [[ -z "$updated_at" ]]; then
        perror "Error: add_to_db requires title, status, created_at, and updated_at"
        return 1
    fi

    jq -n --arg title "$title" --arg status "$status" --arg created_at "$created_at" --arg updated_at "$updated_at" --arg tags "$tags" --arg supertasks "$supertasks" --arg subtasks "$subtasks" '{
        title: $title,
        status: $status,
        created_at: $created_at,
        updated_at: $updated_at,
        tags: ($tags | split(",") | map(select(length > 0))),
        supertasks: ($supertasks | split(",") | map(select(length > 0))),
        subtasks: ($subtasks | split(",") | map(select(length > 0)))
    }' | jq -s '.[0] + .[1]' - "$TASK_TASKS_JSON" > "$TASK_DIR/tasks.tmp.json" && mv "$TASK_DIR/tasks.tmp.json" "$TASK_TASKS_JSON"
}

commit() {
    # Commit changes to the git repository with a message
    local message="$1"

    if [[ -z "$message" ]]; then
        perror "Error: commit requires a message"
        return 1
    fi

    (cd "$TASK_DIR" && git add . && git commit -m "$message")
}

csv_add() {
    # Generalized function to add items to a comma-separated list in a status file
    local line_number="$1"
    local items_to_add="$2"
    local field_name="$3"

    if [[ -z "$line_number" ]] || [[ -z "$items_to_add" ]] || [[ -z "$field_name" ]]; then
        perror "Error: csv_add requires line_number, items_to_add, and field_name"
        return 1
    fi

    local temp_file="$TASK_DIR/current_csv.tmp"

    sed -n "${line_number}p" "$taskstatuspath" | sed 's/.*: //' | tr -d '\n' > "$temp_file"

    for item in $(echo "$items_to_add" | tr ',' '\n'); do
        item=$(echo "$item" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')  # trim whitespace

        # Check if item already exists in the list
        if ! grep -q "^${item}$" "$temp_file"; then
            if [[ -s "$temp_file" ]]; then
                echo -n "," >> "$temp_file"
            fi
            echo "$item" >> "$temp_file"
        fi
    done

    sed -i "${line_number}s/.*/$(echo "$field_name"): $(cat "$temp_file")/" "$taskstatuspath"
    rm "$temp_file"
}

csv_remove() {
    # Generalized function to remove items from a comma-separated list in a status file
    local line_number="$1"
    local items_to_remove="$2"
    local field_name="$3"

    if [[ -z "$line_number" ]] || [[ -z "$items_to_remove" ]] || [[ -z "$field_name" ]]; then
        perror "Error: csv_remove requires line_number, items_to_remove, and field_name"
        return 1
    fi

    local temp_file="$TASK_DIR/current_csv.tmp"

    # Extract current value from the specified line, remove the field prefix
    sed -n "${line_number}p" "$taskstatuspath" | sed 's/.*: //' | tr -d '\n' > "$temp_file"

    # Remove items from the list
    for item in $(echo "$items_to_remove" | tr ',' '\n'); do
        item=$(echo "$item" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')  # trim whitespace
        sed -i "s/${item}//g" "$temp_file"
    done

    # Clean up multiple commas and leading/trailing commas
    sed -i 's/,,/,/g;s/^,//;s/,$//' "$temp_file"

    # Update the line in the status file
    sed -i "${line_number}s/.*/$(echo "$field_name"): $(cat "$temp_file")/" "$taskstatuspath"

    rm "$temp_file"
}

date_iso8601() {
    # Return the current date in ISO 8601 format (UTC)
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

get_paths() {
    title="$1"

    if [[ -z "$title" ]]; then
        perror "Error: get_paths requires a title argument"
        exit 1
    fi

    # get paths and formatted title for a given task title
    TITLE_FORMATTED="${title// /_}"
    if [[ $title == [a-m]* ]]; then
        TASKPATH="$TASK_DIR/tasks/a-m/$title_formatted.md"
        TASKSTATUSPATH="$TASK_DIR/tasks/a-m/$title_formatted.status"
    else
        TASKPATH="$TASK_DIR/tasks/n-z/$title_formatted.md"
        TASKSTATUSPATH="$TASK_DIR/tasks/n-z/$title_formatted.status"
    fi
}

grep_line_unordered() {
    # grep from a specific line in task status files, matching
    # a comma separated list, where the line contains the
    # same items but in any order

    local line="$1"
    # TODO Implement
}

list_titles() {
    # List all task titles from the active directory
    find . -type f -name "*.md" | sed 's/.md//;s/_/ /g'
}

perror() {
    # Print an error message to stderr
    local message="$1"
    echo "Error: $message" >&2
}

touch_status() {
    # Update the "Updated At" timestamp in the task's status file to the current time
    local title="$1"
    get_paths
    if [[ -f "$TASKSTATUSPATH" ]]; then
        sed -i "4s/.*/Updated At: $(date_iso8601)/" "$TASKSTATUSPATH"
    else
        echo "Status file for task '$title' does not exist."
        exit 1
    fi
}

update_field() {
    # Generalized function to update a field in the tasks.json database
    local title="$1"
    local field="$2"
    local value="$3"
    local operation="$4"

    if [[ -z "$title" ]] || [[ -z "$field" ]] || [[ -z "$operation" ]]; then
        echo "Error: update_field requires title, field, and operation" >&2
        return 1
    fi

    local jq_filter

    case "$operation" in
        set)
            if [[ "$field" == "status" ]] || [[ "$field" == "title" ]]; then
                # Simple string field
                jq_filter="(.[] | select(.title == \$title) | .$field) = \$value"
            else
                echo "Error: 'set' operation only supported for status and title fields" >&2
                return 1
            fi
            ;;
        add)
            # Array field: append items
            jq_filter="(.[] | select(.title == \$title) | .$field) += (\$value | split(\",\") | map(select(length > 0)))"
            ;;
        remove)
            # Array field: remove items
            jq_filter="(.[] | select(.title == \$title) | .$field) -= (\$value | split(\",\") | map(select(length > 0)))"
            ;;
        *)
            echo "Error: operation must be 'set', 'add', or 'remove'" >&2
            return 1
            ;;
    esac

    jq --arg title "$title" --arg value "$value" "$jq_filter" "$TASK_TASKS_JSON" > "$TASK_DIR/tasks.tmp.json" && \
        mv "$TASK_DIR/tasks.tmp.json" "$TASK_TASKS_JSON"
}

################
### COMMANDS ###
################

task_init() {
    git init "$TASK_DIR"

    # Make sure the necessary directories and files exist
    if [[ ! -d "$TASK_ACTIVE_DIR/a-m" ]]; then
        mkdir -p "$TASK_ACTIVE_DIR/a-m"
    fi
    if [[ ! -d "$TASK_ACTIVE_DIR/n-z" ]]; then
        mkdir -p "$TASK_ACTIVE_DIR/n-z"
    fi
    if [[ ! -d "$TASK_ARCHIVE_DIR/" ]]; then
        mkdir -p "$TASK_ARCHIVE_DIR"
    fi

    if [[ ! -f "$TASK_TASKS_JSON" ]]; then
        echo "[]" > "$TASK_TASKS_JSON"
    fi
    if [[ ! -f "$TASK_TAGS_JSON" ]]; then
        echo "[]" > "$TASK_TAGS_JSON"
    fi

    if [[ ! -f "$TASK_DIR/.gitignore" ]]; then
        echo "$(basename $TASK_TASKS_JSON)\n$(basename $TASK_TAGS_JSON)" > "$TASK_DIR/.gitignore"
    fi

    if [[ ! -d "$TASK_DIR/.git" ]]; then
        (cd "$TASK_DIR" && git init)
        echo "#!/bin/bash\n\ntask sync" > "$TASK_DIR/.git/hooks/post-checkout"
        chmod +x "$TASK_DIR/.git/hooks/post-checkout"
        commit "Initialize repository"
        echo "Initialized task repository at $TASK_DIR"
    else
        echo "#!/bin/bash\n\ntask sync" > "$TASK_DIR/.git/hooks/post-checkout"
        chmod +x "$TASK_DIR/.git/hooks/post-checkout"
        echo "Task repository already initialized at $TASK_DIR"
    fi

}

task_add() {
    local title="$1"
    local tags="$2"
    local supertasks="$3"
    local subtasks="$4"
    local time="$(date_iso8601)"

    get_paths

    if [[ -f "$TASKPATH" ]]; then
        perror "Task '$title' already exists. Use 'task edit \"$title\"' to modify it."
        exit 1
    fi

    echo "# $title\n\n" > "$TASKPATH"
    echo "$title\nopen\n$time\n$time\n$tags\n$supertasks\n$subtasks"

    add_to_db "$title" "open" "$time" "$time" "$tags" "$supertasks" "$subtasks"

    $EDITOR $TASKPATH
    commit "Add task '$title'"
}

task_refresh() {
    if [[ ! -f "$TASK_TASKS_JSON" ]]; then
        echo "[]" > "$TASK_DIR/tasks.json"
    fi

    for task_file in "$TASK_DIR"/active/*/*.md; do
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
    touch_status "$title"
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
        ) | .title' "$TASK_DIR/tasks.json"
}

task_git() {
    cd "$TASK_DIR" && git "$@"
}

task_ls() {
    jq -r '.[].title' "$TASK_TASKS_JSON"
}

task_lsold() {
    cd "$TASK_ARCHIVE_DIR" && find . -type f -name "*.md" | sed 's/.md//;s/_/ /g'
}

task_lstag() {
    local tag="$1"
    jq -r --arg tag "$tag" '.[] | select(.tags | index($tag)) | .title' "$TASK_DIR/tasks.json"
}

task_lstags() {
    jq -r '.[].name' "$TASK_TAGS_JSON"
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

    jq --arg title "$title" 'del(.[] | select(.title == $title))' "$TASK_TASKS_JSON" > "$TASK_DIR/tasks.tmp.json"
    mv "$TASK_DIR/tasks.tmp.json" "$TASK_TASKS_JSON"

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

    jq --arg old_title "$old_title" --arg new_title "$new_title" '(.[] | select(.title == $old_title) | .title) = $new_title' "$TASK_TASKS_JSON" > "$TASK_DIR/tasks.tmp.json"
    mv "$TASK_DIR/tasks.tmp.json" "$TASK_TASKS_JSON"

    commit "Update task title from '$old_title' to '$new_title'"
}

task_update_status() {
    local title="$1"
    local new_status="$2"
    get_paths
    if [[ ! -f "$TASKPATH" ]]; then
        echo "Task '$title' does not exist."
        exit 1
    fi

    if [[ "$new_status" = "$CLOSED_STATUS" ]]; then
        mv "$TASKPATH" "${TASK_ARCHIVE_DIR}/${taskpath#$TASK_ACTIVE_DIR/}"
        mv "$TASKSTATUSPATH" "${TASK_ARCHIVE_DIR}/${taskstatuspath#$TASK_ACTIVE_DIR/}"

        jq --arg title "$title" \
            'del(.[] | select(.title == $title))' "$TASK_TASKS_JSON" >
            "$TASK_DIR/tasks.tmp.json" ||
            (perror "Failed to remove task from tasks.json" && exit 1)

        mv "$TASK_DIR/tasks.tmp.json" "$TASK_TASKS_JSON"
        commit "Close and archive task '$title'"
    else
        echo "$title\n$new_status\n$(date_iso8601)\n$(date_iso8601)" > "$TASKSTATUSPATH"

        jq --arg title "$title" --arg new_status "$new_status" \
            '(.[] | select(.title == $title) | .status) = $new_status' "$TASK_TASKS_JSON" >
            "$TASK_DIR/tasks.tmp.json" ||
            (perror "Failed to update status in tasks.json" && exit 1)

        mv "$TASK_DIR/tasks.tmp.json" "$TASK_TASKS_JSON"
        commit "Update task '$title' status to '$new_status'"
    fi
}

task_update_tags_add() {
    local tags="$1"
    local title="$2"

    csv_add 5 "$tags" "Tags"
    update_field "$title" "tags" "$tags" "add"
    commit "Add tags '$tags' to task '$title'"
}

task_update_tags_remove() {
    local tags="$1"
    local title="$2"

    csv_remove 5 "$tags" "Tags"
    update_field "$title" "tags" "$tags" "remove"
    commit "Remove tags '$tags' from task '$title'"
}

task_update_supertasks_add() {
    local tasks="$1"
    local title="$2"

    csv_add 6 "$tasks" "Supertasks"
    update_field "$title" "supertasks" "$tasks" "add"
    commit "Add supertasks '$tasks' to task '$title'"
}

task_update_supertasks_remove() {
    local tasks="$1"
    local title="$2"

    csv_remove 6 "$tasks" "Supertasks"
    update_field "$title" "supertasks" "$tasks" "remove"
    commit "Remove supertasks '$tasks' from task '$title'"
}

task_update_subtasks_add() {
    local tasks="$1"
    local title="$2"

    csv_add 7 "$tasks" "Subtasks"
    update_field "$title" "subtasks" "$tasks" "add"
    commit "Add subtasks '$tasks' to task '$title'"
}

task_update_subtasks_remove() {
    local tasks="$1"
    local title="$2"

    csv_remove 7 "$tasks" "Subtasks"
    update_field "$title" "subtasks" "$tasks" "remove"
    commit "Remove subtasks '$tasks' from task '$title'"
}

##################
### MAIN LOGIC ###
##################

# Create necessary directories and files if they don't exist
if [[ ! -d "$TASK_DIR" ]]; then
    mkdir -p "$TASK_DIR"
fi

# Set default editor if $EDITOR is not set
if [ -z "$EDITOR" ]; then
    EDITOR="$DEFAULT_EDITOR"
fi
