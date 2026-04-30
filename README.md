# task: A simple Git-based task manager

task is a simple git-based task manager that allows you to manage tasks using git.
It is inspired by [pass](https://www.passwordstore.org/).

## Design Principles

- **Simplicity**: task should be simple to use and understand, with a minimal
  set of commands and options.
- **Git Integration**: task should leverage git for version control, allowing
  you to track changes to tasks over time, collaborate with others, and easily
  manage tasks across multiple devices.
- **Flexibility**: task should be flexible enough to accommodate different
  workflows and use cases, allowing you to organize tasks in a way that makes
  sense for you.
- **Performance**: task should be fast and responsive, even with a large number
  of tasks.
- **Extensibility**: task should be designed in a way that allows for future
  extensions and improvements without breaking existing functionality.

## Installation

Clone the repo, run `build.sh` (which copies the `post-checkout.sh` hook into
`task.sh`), then somehow add `task.sh` to your PATH:

```shell
git clone https://github.com/bmoneill/task
cd task
sudo ln -s $(pwd)/task.sh /usr/local/bin/task
```

## Dependecies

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

## Tasks

Individual tasks are represented by two files: a `.md` file that contains the
task description and a `.status` file. The `.status` file contains metadata about
the task:

```toml
Title: My Task
Status: open
Created At: 2020-01-01T12:00:00Z
Updated At: 2020-01-01T12:00:00Z
Tags: tag1,tag2
Supertasks: bigtask1,bigtask2
Subtasks: smalltask1,smalltask2
```

A JSON index of tasks and tasks based on tags is generated locally on checkout
and gitignored to avoid potential merge conflicts. This allows for quick lookups
for large collections of tasks, and necessitates the use of `jq`.

## Commands

### General

- `task add "Task Title" --tags tag1,tag2 --supertasks task1,task2 --subtasks task3,task4`:
  Add a new task with the specified title, tags, supertasks, and subtasks, and
  opens the description in the default editor.
- `task edit "Task Title"`: Edit the description of a task in the default editor.
- `task find --tags <tags> --supertasks [tasks] --subtasks [tasks]`: Search for
  tasks with titles, tags, supertasks, and subtasks matching the term.
- `task git <git-args>`: Run a git command within the task repository.
- `task grep "search term"`: Search for tasks with description containing the
  term.
- `task ls <ls-args>`: List all active tasks.
- `task lsold <ls-args>`: List all archived tasks.
- `task lstag <tag>`: List all active tasks with the specified tag.
- `task lstags`: List all tags and the active tasks associated with them.
- `task rm <rm-args> "Task Title"`: Delete a task.
- `task show "Task Title"`: Show the details of a task, including its description,
  status, tags, supertasks, and subtasks.
- `task sync`: Automatically run post-checkout. Update JSON database files.
- `task update "Task Title" --title "New Title"`: Update the title of a task.
- `task update "Task Title" --status open|in-progress|closed`: Update the status
  of a task.
- `task update "Task Title" --tags tag1,tag2`: Update the tags of a task.
- `task update "Task Title" --supertasks bigtask1,bigtask2`: Update the supertasks
  of a task.
- `task update "Task Title" --subtasks smalltask1,smalltask2`: Update the
  subtasks of a task.
