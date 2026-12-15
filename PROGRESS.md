# FairScreen: Progress Log

# I asked Claude to keep track of everything I do, including the commands I run, the tasks I complete, and the concepts I learn, and document everything in this progress file.

A running record of what's been built and learned, newest day first.

## 2026-12-14: Day 1, environment and repo setup

### Done
- [x] Checked the Ubuntu (WSL) environment:
  - `whoami`: shows the user I'm logged in as
  - `pwd`: print working directory, the folder I'm in right now
  - `lsb_release -a`: shows the Linux distribution and version (Ubuntu 24.04)
  - `git --version`: confirms Git is installed
  - `python3 --version`: confirms Python is installed (on Ubuntu it's `python3`, not `python`)
- [x] Installed `make`, which was missing (`make: command not found`):
  - `sudo apt update`: as admin, refreshes the list of available software (installs nothing)
  - `sudo apt install make`: as admin, installs make
  - `make --version`: confirms the install
- [x] Created the project folder on the Linux side:
  - `mkdir -p ~/code/fairscreen`, then `cd ~/code/fairscreen`, then `pwd` to confirm the location
- [x] `git init`: turned the folder into a Git repo
- [x] Copied the planning docs in from the Windows side with `cp /mnt/c/<windows-path>/*.md .`
- [x] Set up Git identity and defaults with `git config --global`: `user.name`, `user.email`, `core.autocrlf input`, `init.defaultBranch main`
- [x] Renamed the branch from `master` to `main` (`git branch -M main`), because the repo was initialized before the default was set
- [x] First commit: "Add project planning docs"
  - `git status`, `git add .`, `git commit -m "..."`
- [x] Installed the GitHub CLI and logged in: `sudo apt install gh -y`, `gh auth login`
- [x] Removed personal details from the planning docs before publishing
- [x] Turned the project overview into `README.md` and merged the concepts log into this `PROGRESS.md`, going from 5 docs to 4

### Concepts learned
- **WSL**: a real Linux running inside Windows. The repo lives on the Linux filesystem (`~/code/fairscreen`), not under `/mnt/c/`, because cross-filesystem access is slow and causes line-ending and permission bugs.
- **`/mnt/c`**: the Windows C: drive as seen from Ubuntu.
- **sudo**: runs a command as admin, which is why it asks for a password.
- **apt**: Ubuntu's package manager, used to install software.
- **make**: runs named shortcuts saved in a `Makefile`. Later, `make data` will download the raw datasets with one command (DATA-01).
- **mkdir -p**: makes a folder plus any missing parent folders, and doesn't error if it already exists.
- **ls -la**: lists a folder. `-l` gives the long view (sizes, dates, permissions) and `-a` shows hidden files like `.git`.
- **`*` and `.`**: `*.md` matches every file ending in `.md`. `.` means "the folder I'm in".
- **Git basics**: `git init` creates the hidden `.git` folder that stores history. `git status` shows untracked files in red and staged files in green. `git add` stages files. `git commit` saves a snapshot.
- **core.autocrlf input**: Windows ends lines with two invisible characters and Linux with one. This setting converts to the Linux style on commit, so scripts don't break.
- **Markdown (`.md`)**: plain text with simple formatting, which GitHub renders nicely.
- **`git commit --amend`**: rewrites the last commit. That's safe before pushing, but it rewrites history after.
- **`git add -A`**: stages everything, including deleted files. Plain `git add .` can miss deletions in older Git versions.
- **`git remote -v`**: shows which GitHub repo, if any, this folder is linked to.

### Next
- [ ] Push to GitHub: `gh repo create fairscreen --public --source=. --push`
- [ ] Lesson 2: Python environment with `uv` and the project layout
- [ ] Lesson 3: pick a public resume dataset and record its license in `DATA_SOURCES.md`
