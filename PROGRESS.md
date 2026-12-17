# FairScreen: Progress Log

# I asked Claude to keep track of everything I do, including the commands I run, the tasks I complete, and the concepts I learn, and document everything in this progress file.

A running record of what's been built and learned, newest day first.

## 2026-12-16 (late): Day 2: cloud architecture decision

### Done
- [x] Turned off Antigravity's AI code suggestions, so the code I write is my own
- [x] Decided the architecture: cloud-first. Resumes come in through an API (FastAPI), get stored in an S3 bucket, and a worker reads them from S3, scores them and writes results back. Public datasets also live in S3. Built production-shaped, at dev scale
- [x] Decided to drop the local-folder `paths.py` and replace it with a settings module (`src/fairscreen/config.py`, pydantic-settings) that reads the storage location from an env var (`FAIRSCREEN_DATA_URI`: the S3 bucket/prefix in dev, a local or temp folder for tests). Why: the system is cloud-first, so no module should hard-code a folder; the same code must run against S3 and against a local folder
- [x] Updated README.md, REQUIREMENTS.md and FAIRSCREEN_LEARNING_MAP.md for the S3 plan (new requirements DATA-12, DATA-13, API-09, OPS-11, OPS-12)

### Concepts learned
- **FastAPI vs Django**: FastAPI is a small, fast framework for APIs with automatic request validation (Pydantic) and docs; Django is a full web framework (admin, ORM, templates). FairScreen only needs an API, so FastAPI.
- **No hard-coded paths**: where data lives is config (an env var), not code. Change the env var, not the code, to switch between S3 and a local folder.
- **S3 as storage behind the API**: the API doesn't keep files on its own disk; it puts them in a bucket so the API and worker can run anywhere and share the same data.

### Next
- [ ] AWS billing alarm (OPS-10), before creating anything in AWS
- [ ] S3 bucket + least-privilege IAM identity (OPS-11, OPS-12)
- [ ] Settings module `src/fairscreen/config.py` that reads `FAIRSCREEN_DATA_URI` from env vars, with a local fallback for tests (DATA-12)
- [ ] Pick a public resume dataset and record its license in `DATA_SOURCES.md`

## 2026-12-16: Day 2, Python project setup with uv + first fix

### Done
- [x] Created the Python project with `uv init --package`: made `pyproject.toml`, `uv.lock`, `.python-version` (3.12), and the `src/fairscreen/` layout with a `main()` that prints a hello message
- [x] Created the virtual environment (`.venv/`) with uv
- [x] Pushed the repo to GitHub (public): github.com/itsmanishgautam/fairscreen
- [x] Fixed `.gitignore`: removed `pyproject.toml`, `uv.lock`, `.python-version` (these MUST be committed) and added `__pycache__/`, `*.pyc`, `.env`, `data/`, `models/`
- [x] Fixed `pyproject.toml`: real description, removed email from `authors` (repo is public)
- [x] Checked the env still works: `uv sync`, `uv run fairscreen` prints `Hello from fairscreen!`
- [x] Reviewed changes with `git diff` before committing
- [x] Commit: "chore: fix .gitignore and pyproject metadata"

### Concepts learned
- **uv**: fast Python tool that makes the virtual environment, installs libraries, and locks versions.
- **`uv init --package`**: starts a project with a `src/` layout and a runnable command (`[project.scripts]`).
- **pyproject.toml**: the project's ID card: name, version, Python version, dependencies.
- **uv.lock**: records the exact version of every library, so anyone who clones gets the same setup. Commit it.
- **.python-version**: tells uv which Python to use. Commit it.
- **.venv/**: the installed libraries. Big, machine-specific, rebuilt by `uv sync`. Never commit it.
- **.gitignore**: list of files git should not track. It does not untrack files already committed.
- **`.env`**: will hold API keys. Never commit it; public repos get scanned by bots.
- **`uv sync`**: makes `.venv` match `pyproject.toml` + `uv.lock`.
- **`uv run <cmd>`**: runs a command inside the project's environment without activating it.
- **nano**: terminal text editor. Ctrl+K cut line, Ctrl+O save, Ctrl+X exit.
- **`cat`**: prints a file to the screen.
- **`git diff`**: shows exactly what changed (red `-` removed, green `+` added) before you commit.
- **"No newline at end of file"**: the last line lacks a line break; Unix tools expect one.
- **LF vs CRLF**: in a Windows editor, set line endings to LF for files in the Linux repo.
- **`git log --oneline`**: one line per commit. `HEAD -> main` is your latest local commit; `origin/main` is what GitHub has.
- **TOML syntax**: one missing brace or quote breaks the whole file. Always `cat` after editing.
- Removing data from a file does not remove it from git history.

### Next
- [ ] `git push` the fix commit
- [ ] Optional: switch git email to GitHub noreply address
- [ ] Lesson 2 continued: add first libraries with `uv add` (pandas)
- [ ] Lesson 3: pick a public resume dataset and record its license in `DATA_SOURCES.md`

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
