<div align="center">
    <h1><b>task</b></h1>
    <h4>A simple Git-based task manager</h4>
</div>

task is a simple git-based task manager that allows you to manage tasks using git.
It is inspired by [pass](https://www.passwordstore.org/).

## Table of Contents

- [Installation](#installation)
  - [Dependencies](#dependencies)
- [Structure](#structure)
  - [Filesystem](#filesystem)
  - [Tasks](#tasks)
- [Commands](#commands)
  - [Creating and Searching Tasks](#creating-and-searching-tasks)
  - [Listing Tasks](#listing-tasks)
  - [Modifying Tasks](#modifying-tasks)
  - [Miscellaneous](#miscellaneous)
- [Bugs](#bugs)
- [License](#license)

## Installation

Clone the repo and somehow add `task.sh` to your PATH:

```shell
git clone https://github.com/bmoneill/task
cd task && sudo ln -s $(pwd)/task.sh /usr/local/bin/task
```

### Dependencies

- A Unix-like environment (Linux, macOS, WSL)
- A text editor
- [git](https://git-scm.com/)
- [bash](https://www.gnu.org/software/bash/)
- [jq](https://jqlang.org/)

## Structure

### Filesystem

```shell
active/ # Directory for active tasks
  a-m/ # Directory for tasks starting with 'a' to 'm'
    a-task.md
    a-task.status
  n-z/ # Directory for tasks starting with 'n' to 'z'
    other-task.md
    other-task.status
archived/ # Closed/completed tasks
.tasks.json # gitignored task index
.tags.json # gitignored index based on tags
```

### Tasks

Individual tasks are represented by two files: a `.md` file that contains the
task description and a `.status` file. The `.status` file contains metadata about
the task:

```yaml
Title: My Task
Status: open
Created At: 2020-01-01T12:00:00Z
Updated At: 2020-01-01T12:00:00Z
Tags: tag1,tag2
Supertasks: bigtask1,bigtask2
Subtasks: smalltask1,smalltask2
```

Task statuses can be any string, but setting a task's status to
"closed" will archive it, and it will no longer be visible using
any command other than `task lsold`. Recommended statuses are "open",
"in-progress", and "closed".

A JSON index of tasks and tasks based on tags is generated locally on checkout
and gitignored to avoid potential merge conflicts. This allows for quick lookups
for large collections of tasks, and necessitates the use of `jq`.

## Commands

### Creating and Searching Tasks

- `task add "Task Title" --tags tag1,tag2 --supertasks task1,task2 --subtasks task3,task4`:
  Add a new task with the specified title, tags, supertasks, and subtasks, and
  opens the description in the default editor.
- `task find --tags <tags> --supertasks [tasks] --subtasks [tasks]`: Search for
  tasks with titles, tags, supertasks, and subtasks matching the term.
- `task grep "search term"`: Search for tasks with description containing the
  term.
- `task rm "Task Title"`: Delete a task.

### Listing Tasks

- `task ls`: List all active tasks.
- `task lsold`: List all archived tasks.
- `task lstag <tag>`: List all active tasks with the specified tag.
- `task lstags`: List all tags and the active tasks associated with them.
- `task show "Task Title"`: Show the details of a task, including its description,
  status, tags, supertasks, and subtasks.

### Modifying Tasks

- `task edit "Task Title"`: Edit the description of a task in the default editor.
- `task update "Task Title" --title "New Title"`: Update the title of a task.
- `task update "Task Title" --status open|in-progress|closed`: Update the status
  of a task.
- `task update "Task Title" --tags --add tag1,tag2`: Add tags to a task.
- `task update "Task Title" --tags --remove tag1,tag2`: Remove tags from a task.
- `task update "Task Title" --supertasks --add bigtask1,bigtask2`: Add
  supertasks to a task.
- `task update "Task Title" --supertasks --remove bigtask1,bigtask2`: Remove
  supertasks from a task.
- `task update "Task Title" --subtasks --add smalltask1,smalltask2`: Add
  subtasks to a task.
- `task update "Task Title" --subtasks --remove smalltask1,smalltask2`: Remove
  subtasks from a task.

### Miscellaneous

- `task init`: Initialize a new task repository. This should be run once before
  using any other commands.
- `task git <git-args>`: Run a git command within the task repository.
- `task sync`: Automatically run post-checkout. Update JSON database files. You
  should not need to run this command manually.

## Bugs

If you find a bug, submit an issue, PR, or email me with a description and/or patch.

## License

Copyright (c) 2026 Ben O'Neill <ben@oneill.sh>. This work is released under
the terms of the MIT License. See [LICENSE](LICENSE) for the license terms.
