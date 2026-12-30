#!/usr/bin/env bash
# test.sh - Tests for task, run in a temporary directory.
# Usage: ./test.sh [task.sh] [bash]
# Runs the given script with the given bash, by default the task.sh next to this file and the bash
# that runs this file. make install is tested with the Makefile next to the script.

set -u

script="${1:-$(dirname "$0")/task.sh}"
bash="${2:-$BASH}"

# Seconds until a command counts as hanging
limit=20

#############
### SETUP ###
#############

# Nothing below may reach the real tasks or git configuration of whoever runs this
tmp="$(mktemp -d)" || exit 1
trap 'cd / && rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" TASK_DIR="$tmp/my tasks"
unset TASK_ACTIVE_DIR TASK_ARCHIVE_DIR TASK_TASKS_JSON TASK_TAGS_JSON BASH_ENV CDPATH
# These are set when running from a git hook, for example
while read -r var; do
    unset "$var"
done < <(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export EDITOR=true

script="$(cd "$(dirname "$script")" && pwd)/$(basename "$script")" || exit 1
bash="$(command -v "$bash")" || exit 1

# The first bash on PATH is the one that runs task, also from the post-checkout hook
mkdir "$HOME" "$tmp/bin" || exit 1
cp "$script" "$tmp/bin/task" || exit 1
chmod +x "$tmp/bin/task" || exit 1
ln -s "$bash" "$tmp/bin/bash" || exit 1
export PATH="$tmp/bin:$PATH"
cd "$tmp" || exit 1

###############
### HELPERS ###
###############

command=""
checks=0
failures=0

fail() {
    # Report a failed check
    failures=$((failures + 1))
    printf 'FAIL: %s\n' "$1"
}

is() {
    # Check that a value is the expected one
    local name="$1"
    local got="$2"
    local want="$3"

    checks=$((checks + 1))
    if [[ "$got" != "$want" ]]; then
        fail "$command: $name"
        printf '%s\n' "$want" | sed 's/^/    want: /'
        printf '%s\n' "$got" | sed 's/^/    got:  /'
    fi
}

t() {
    # Run task with the given arguments. Check its exit status, and that it leaves nothing uncommitted.
    local want="$1"
    local end=$((SECONDS + limit))
    local pid status
    shift

    command="task $*"
    # -m gives the command its own process group, so that all of it can be killed. The outer
    # redirection hides a harmless setpgid warning of bash 3.2.
    set -m
    { "$tmp/bin/task" "$@" > "$tmp/out" 2> "$tmp/err" < /dev/null & } 2>/dev/null
    pid=$!
    set +m
    while kill -0 "$pid" 2>/dev/null; do
        if [[ $SECONDS -ge $end ]]; then
            kill -9 -- "-$pid"
            echo "killed after $limit seconds" >> "$tmp/err"
            break
        fi
        sleep 0.1
    done
    wait "$pid" 2>/dev/null
    status=$?

    checks=$((checks + 1))
    if [[ $status -ne $want ]]; then
        fail "$command: exit status $status instead of $want"
        tail -n 5 "$tmp/err" | sed 's/^/    /'
    fi
    if [[ -d "$TASK_DIR/.git" ]]; then
        is "git status" "$(git -C "$TASK_DIR" status --porcelain)" ""
    fi
}

out() {
    # Print the sorted output of the last command
    LC_ALL=C sort "$tmp/out"
}

field() {
    # Print the value of a field in a .status file
    sed -n "s/^$2: //p" "$TASK_DIR/$1.status"
}

files() {
    # Print the names of the files in a directory of the task repository
    (cd "$TASK_DIR/$1" 2>/dev/null && ls)
}

index() {
    # Print the indexes in a form that can be compared. The order depends on the order of the commands.
    jq -S 'sort_by(.title)' "$TASK_DIR/.tasks.json"
    jq -c . "$TASK_DIR/.tags.json"
}

commits() {
    # Print the number of commits
    git -C "$TASK_DIR" rev-list --count HEAD
}

echo "Testing $script with $("$bash" --version | head -n 1)"

###################
### BEFORE INIT ###
###################

t 0 help
is "output" "$(head -n 1 "$tmp/out")" "Usage: task <command> [options]"
t 1
t 1 bogus
t 1 ls
is "error" "$(cat "$tmp/err")" "Error: No task repository at $TASK_DIR. Run 'task init' to create it."

############
### INIT ###
############

t 0 init
is "commits" "$(commits)" 1
is ".gitignore" "$(cat "$TASK_DIR/.gitignore")" $'.tasks.json\n.tags.json'

t 0 init
is "commits" "$(commits)" 1
is ".gitignore" "$(cat "$TASK_DIR/.gitignore")" $'.tasks.json\n.tags.json'

###########
### ADD ###
###########

t 0 add "fix bike" -t "home, work" -s "buy tube,pump" -S "spring tasks"
is "description" "$(cat "$TASK_DIR/active/a-m/fix_bike.md")" "# fix bike"
is "title" "$(field active/a-m/fix_bike Title)" "fix bike"
is "status" "$(field active/a-m/fix_bike Status)" "open"
is "index" "$(jq -c '.[] | [.title, .status, .tags, .supertasks, .subtasks]' "$TASK_DIR/.tasks.json")" \
    '["fix bike","open",["home","work"],["spring tasks"],["buy tube","pump"]]'

t 0 add Alpha -t work
t 0 add zebra
is "a-m" "$(files active/a-m/ | grep Alpha)" $'Alpha.md\nAlpha.status'
is "n-z" "$(files active/n-z/)" $'zebra.md\nzebra.status'

# The second title has the same file name as the first
count="$(commits)"
t 1 add "fix bike"
t 1 add fix_bike
t 1 add "no argument" -t
t 1 add "bad option" -x
for title in "" " " -t .hidden a/b a,b ../escaped $'two\nlines'; do
    t 1 add "$title"
done
is "commits" "$(commits)" "$count"

###############
### LISTING ###
###############

t 0 ls
is "output" "$(out)" $'Alpha\nfix bike\nzebra'
t 0 lstags
is "output" "$(out)" $'home\nwork'
t 0 lstag work
is "output" "$(out)" $'Alpha\nfix bike'
t 0 lstag wor
is "output" "$(out)" ""
t 1 lstag
t 0 find -t work,home
is "output" "$(out)" "fix bike"
t 0 find -t work -s "pump, buy tube" -S "spring tasks"
is "output" "$(out)" "fix bike"
t 0 find -t work,nope
is "output" "$(out)" ""
t 0 show "fix bike"
is "output" "$(sed -n -e 1p -e '$p' "$tmp/out")" $'Title: fix bike\n# fix bike'

echo "call the shop -now" >> "$TASK_DIR/active/a-m/Alpha.md"
t 0 edit Alpha
t 1 edit nope
t 1 edit fix_bike
t 1 show fix_bike

# Without a change there is nothing to commit
count="$(commits)"
t 0 edit Alpha
is "commits" "$(commits)" "$count"

# The task is not added if the editor fails, unless something was written
EDITOR=false
t 1 add unwanted
is "files" "$(files active/n-z/ | grep unwanted)" ""
t 0 ls
is "output" "$(out)" $'Alpha\nfix bike\nzebra'
t 1 edit Alpha
is "commits" "$(commits)" "$count"
EDITOR=true
t 0 grep -now
is "output" "$(out)" "$TASK_DIR/active/a-m/Alpha.md:call the shop -now"
t 1 grep nowhere
t 1 grep

##############
### UPDATE ###
##############

t 0 update "fix bike" -a -t 'a/b,c&d, new tag,home,x|y,back\slash'
is "tags" "$(field active/a-m/fix_bike Tags)" 'home,work,a/b,c&d,new tag,x|y,back\slash'
t 0 update "fix bike" -r -t 'wo,c&d,new tag,x|y,back\slash'
is "tags" "$(field active/a-m/fix_bike Tags)" "home,work,a/b"
t 0 lstags
is "output" "$(out)" $'a/b\nhome\nwork'

t 0 update "fix bike" -a -s paint -S "v1.0"
is "subtasks" "$(field active/a-m/fix_bike Subtasks)" "buy tube,pump,paint"
is "supertasks" "$(field active/a-m/fix_bike Supertasks)" "spring tasks,v1.0"
t 0 update "fix bike" -r -s pump -S "spring tasks"
is "subtasks" "$(field active/a-m/fix_bike Subtasks)" "buy tube,paint"
is "supertasks" "$(field active/a-m/fix_bike Supertasks)" "v1.0"

t 0 update zebra "in progress/50%"
is "status" "$(field active/n-z/zebra Status)" "in progress/50%"

t 0 update zebra -T "big zebra"
is "title" "$(field active/a-m/big_zebra Title)" "big zebra"
is "a-m" "$(files active/a-m/ | grep zebra)" $'big_zebra.md\nbig_zebra.status'
is "n-z" "$(files active/n-z/)" ""
t 0 ls
is "output" "$(out)" $'Alpha\nbig zebra\nfix bike'

count="$(commits)"
t 1 update nope open
t 1 update fix_bike open
t 1 update "big zebra" -T Alpha
t 1 update "big zebra" -T a/b
t 1 update "big zebra" -T a,b
t 1 update "big zebra" -a -t ,
is "error" "$(cat "$tmp/err")" "Error: No tags given"
t 1 update "big zebra" " "
updated="$(field active/a-m/big_zebra "Updated At")"
t 0 update "big zebra" -r -t nope
is "updated at" "$(field active/a-m/big_zebra "Updated At")" "$updated"
t 1 update "big zebra"
t 1 update "big zebra" -t home
t 1 update "big zebra" -a -r -t home
is "commits" "$(commits)" "$count"

############
### SYNC ###
############

before="$(index)"
t 0 sync
is "index" "$(index)" "$before"

# The post-checkout hook does the same
rm -f "$TASK_DIR/.tasks.json" "$TASK_DIR/.tags.json"
t 0 git checkout -q -b other
is "index" "$(index)" "$before"

# There is no hook for reset
t 0 git reset -q --hard HEAD~1
t 0 ls
is "output" "$(out)" $'Alpha\nfix bike\nzebra'
t 0 git reset -q --hard ORIG_HEAD
is "index" "$(index)" "$before"
t 1 git diff --quiet HEAD~1

############################
### CLOSING AND REMOVING ###
############################

t 0 update "fix bike" closed -T "snake_case bike" -a -t last
is "tags" "$(field archive/n-z/snake_case_bike Tags)" "home,work,a/b,last"
is "status" "$(field archive/n-z/snake_case_bike Status)" "closed"
t 0 lsold
is "output" "$(out)" "snake_case bike"
t 0 ls
is "output" "$(out)" $'Alpha\nbig zebra'
t 0 lstags
is "output" "$(out)" "work"

t 1 rm nope
t 1 rm big_zebra
t 0 rm Alpha
is "a-m" "$(files active/a-m/)" $'big_zebra.md\nbig_zebra.status'
t 0 lstags
is "output" "$(out)" ""
t 0 rm "big zebra"
t 0 ls
is "output" "$(out)" ""

# Closing another task with the title of an archived one keeps both
for number in 1 2 3; do
    t 0 add weekly -t "week $number"
    # Commands tell them apart by the time of the last update, in seconds
    sleep 1
    t 0 update weekly "closed "
done
is "archive" "$(files archive/n-z/ | grep weekly)" \
    $'weekly.2.md\nweekly.2.status\nweekly.3.md\nweekly.3.status\nweekly.md\nweekly.status'
is "tags" "$(field archive/n-z/weekly Tags),$(field archive/n-z/weekly.3 Tags)" "week 1,week 3"
t 0 lsold
is "output" "$(out)" $'snake_case bike\nweekly\nweekly\nweekly'

# Without an active task, commands use the archived task that was updated last
t 0 show weekly
is "tags" "$(sed -n 's/^Tags: //p' "$tmp/out")" "week 3"
t 1 edit weekly
is "error" "$(cat "$tmp/err")" "Error: Task 'weekly' is closed. Use 'task update \"weekly\" open' to reopen it."
t 1 update weekly closed
t 0 update weekly " in-progress "
is "status" "$(field active/n-z/weekly Status)" "in-progress"
is "tags" "$(field active/n-z/weekly Tags)" "week 3"
t 0 lstag "week 3"
is "output" "$(out)" "weekly"
before="$(index)"
t 0 sync
is "index" "$(index)" "$before"
t 0 rm weekly
t 0 rm weekly
is "archive" "$(files archive/n-z/ | grep weekly)" $'weekly.md\nweekly.status'
t 0 rm weekly
t 1 rm weekly

##################
### REFERENCES ###
##################

t 0 add parent -s "child,child 2,x&y"
t 0 add child -S parent
t 0 add old -s child
t 0 update old closed
t 0 update child -T 'kid|&'
is "subtasks" "$(field active/n-z/parent Subtasks)" 'kid|&,child 2,x&y'
is "subtasks of an archived task" "$(field archive/n-z/old Subtasks)" 'kid|&'
t 0 find -s 'kid|&'
is "output" "$(out)" "parent"
t 0 rm parent
is "supertasks" "$(field 'active/a-m/kid|&' Supertasks)" ""
t 0 find -S parent
is "output" "$(out)" ""
t 0 rm 'kid|&'
is "subtasks of an archived task" "$(field archive/n-z/old Subtasks)" ""

#############
### CLONE ###
#############

# The indexes are not in git
t 0 add keep -t safe
git clone -q "$TASK_DIR" "$tmp/clone"
TASK_DIR="$tmp/clone"
t 1 ls
t 0 sync
t 0 ls
is "output" "$(out)" "keep"

# The clone has no hooks, so only task git updates its index
original="$tmp/my tasks"
TASK_DIR="$original"
t 0 add pulled -t remote
TASK_DIR="$tmp/clone"
t 0 git pull -q
t 0 ls
is "output" "$(out)" $'keep\npulled'
t 0 lstags
is "output" "$(out)" $'remote\nsafe'

##################
### GIT HOOKS ###
##################

# Git sets GIT_DIR and others for hooks, which must not redirect task to that repository
git init -q "$tmp/project"
git -C "$tmp/project" commit -q --allow-empty -m "Start"
count="$(commits)"
export GIT_DIR="$tmp/project/.git" GIT_WORK_TREE="$tmp/project" GIT_INDEX_FILE="$tmp/project/.git/index"
"$tmp/bin/task" add "from hook" > "$tmp/out" 2>&1 < /dev/null
is "exit status" "$?" 0
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
command="task add from a git hook"
is "commits" "$(commits)" "$((count + 1))"
is "commits in the other repository" "$(git -C "$tmp/project" rev-list --count HEAD)" 1
is "git status" "$(git -C "$TASK_DIR" status --porcelain)" ""

####################
### MAKE INSTALL ###
####################

# PREFIX is in the temporary directory too, in case DESTDIR is ignored
dest="$tmp/dest$tmp/usr"
make_task() {
    # Run a make target
    command="make $1"
    make -C "$(dirname "$script")" "$1" DESTDIR="$tmp/dest" PREFIX="$tmp/usr" \
        MANPREFIX="$tmp/usr/share/man" > "$tmp/out" 2>&1
    is "exit status" "$?" 0
}

make_task install
is "files" "$(cd "$tmp/dest" 2>/dev/null && find "$dest" -type f | LC_ALL=C sort)" \
    "$dest/bin/task"$'\n'"$dest/share/man/man1/task.1"
is "installed script" "$("$dest/bin/task" help 2>&1 | head -n 1)" "Usage: task <command> [options]"
make_task uninstall
is "files" "$(find "$tmp/dest" -type f 2>&1)" ""

echo "$checks checks, $failures failed"
[[ $failures -eq 0 ]]
