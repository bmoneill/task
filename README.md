<div align="center">
    <h1><b>task</b></h1>
    <h4>A simple Git-based task manager</h4>
</div>

task is a simple git-based task manager that allows you to manage tasks using git.
It is inspired by [pass](https://www.passwordstore.org/).

## Table of Contents

- [Comparison](#comparison)
- [Installation](#installation)
  - [Dependencies](#dependencies)
- [Structure](#structure)
  - [Filesystem](#filesystem)
  - [Tasks](#tasks)
- [Commands](#commands)
  - [Creating and Removing Tasks](#creating-and-removing-tasks)
  - [Listing Tasks](#listing-tasks)
  - [Modifying Tasks](#modifying-tasks)
  - [Miscellaneous](#miscellaneous)
- [Bugs](#bugs)
- [License](#license)

## Comparison

|                    | task                         | [Taskwarrior](https://taskwarrior.org/) | [todo.txt](https://github.com/todotxt/todo.txt) |
| ------------------ | ---------------------------- | --------------------------------------- | ----------------------------------------------- |
| Storage            | Two text files per task      | SQLite database                         | One line per task in a text file                |
| History            | A git commit per change      | Undo log                                | None built in                                   |
| Sync               | Git remotes                  | Built-in sync                           | Any file sync tool                              |
| Long descriptions  | Markdown file                | Annotations                             | No                                              |
| Grouping           | Tags                         | Projects and tags                       | Projects and contexts                           |
| Task relationships | Supertasks and subtasks      | Dependencies                            | No                                              |
| Priorities         | No                           | Yes                                     | Yes                                             |
| Due dates          | No                           | Yes                                     | By `due:` convention                            |
| Recurring tasks    | No                           | Yes                                     | No                                              |

## Installation

Clone the repo and run `make install`:

```shell
git clone https://github.com/bmoneill/task
cd task
sudo make install
```

This installs `task` and its man page under `/usr/local`. To change the paths,
copy `config.def.mk` to `config.mk` and edit it first. `sudo make uninstall`
removes both files.

### Dependencies

- A Unix-like environment (Linux, macOS, WSL)
- A text editor
- [git](https://git-scm.com/)
- [bash](https://www.gnu.org/software/bash/)
- [jq](https://jqlang.org/)

## Structure

### Filesystem

Tasks are kept in a git repository at `~/.local/share/tasks`, or at `$TASK_DIR` if
it is set:

```shell
active/ # Directory for active tasks
  a-m/ # Directory for tasks starting with 'a' to 'm', ignoring case
    a_task.md
    a_task.status
  n-z/ # Directory for all other tasks
    other_task.md
    other_task.status
archive/ # Closed/completed tasks
  a-m/
  n-z/
.tasks.json # gitignored index of active tasks
.tags.json # gitignored index of their tags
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

Both files are named after the title, with underscores instead of spaces. Titles
cannot be blank, start with `-` or `.`, or contain `/`, `,` or a newline. Renaming
or deleting a task also changes the supertasks and subtasks of other tasks.

Task statuses can be any string, but setting a task's status to
"closed" will archive it, and it will only be visible using `task lsold` and
`task show`. Setting any other status reopens it. Recommended statuses are "open",
"in-progress", and "closed". If there is an archived task with the same title
already, the files of the new one get a number, such as `a_task.2.md`, and commands
use the last one updated.

A JSON index of active tasks and their tags is generated locally and gitignored
to avoid potential merge conflicts. This allows for quick lookups for large
collections of tasks, and necessitates the use of `jq`. The index is updated by
`task add`, `task rm`, and `task update`, and rebuilt on checkout by a git hook
that `task init` installs.

Git does not clone hooks, so run `task init` once after cloning a task repository.
Git also does not run the hook for every command that changes files. `task git`
takes care of that, but run `task sync` after using plain `git pull`.

## Commands

### Creating and Removing Tasks

- `task add "Task Title" [-t tag1,tag2] [-S task1,task2] [-s task3,task4]`:
  Add a new task with the specified title, tags, supertasks, and subtasks, and
  open the description in the default editor.
- `task rm "Task Title"`: Delete a task, or an archived task if there is no active
  one with the title.

### Listing Tasks

- `task find [-t tag1,tag2] [-S task1,task2] [-s task3,task4]`: List active tasks
  that have all of the given tags, supertasks, and subtasks. Without any, list all
  active tasks.
- `task grep "search term"`: Search the descriptions of active tasks for the term.
- `task ls`: List all active tasks.
- `task lsold`: List all archived tasks.
- `task lstag <tag>`: List all active tasks with the specified tag.
- `task lstags`: List all tags of active tasks.
- `task show "Task Title"`: Show the details of a task, including its description,
  status, tags, supertasks, and subtasks.

### Modifying Tasks

- `task edit "Task Title"`: Edit the description of a task in the default editor.
- `task update "Title" [Status] [-T "New Title"] [-a|-r] [-t tag1,tag2] [-S bigtask1,bigtask2] [-s smalltask1,smalltask2]`:
  Update the title, status, tags, supertasks, and subtasks of a task. `-t`, `-S`,
  and `-s` require either `-a` to add the given items or `-r` to remove them.

### Miscellaneous

- `task help`: List all commands and options.
- `task init`: Initialize a new task repository. This should be run once before
  using any other commands, and once after cloning a task repository. It also
  repairs a repository made by an older version.
- `task git <git-args>`: Run a git command within the task repository.
- `task sync`: Rebuild the JSON index. This is run automatically on checkout and by
  `task git`, but should be run manually after plain `git pull` or changing
  `.status` files by hand.

## Bugs

If you find a bug, submit an issue, PR, or email me with a description and/or patch.

## License

Copyright (c) 2026 Ben O'Neill <ben@oneill.sh>. This work is released under
the terms of the MIT License. See [LICENSE](LICENSE) for the license terms.
