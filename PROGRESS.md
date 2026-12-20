# FairScreen: Progress Log

# I asked Claude to keep track of everything I do, including the commands I run, the tasks I complete, and the concepts I learn, and document everything in this progress file.

A running record of what's been built and learned, newest day first.

## 2026-12-20: Day 3: harden the S3 bucket (OPS-11)

### Done
- [x] Block all public access: On (console: S3, then bucket, then Permissions, then Block public access, then Edit, then confirm)
- [x] Default encryption checked: SSE-S3 (Amazon S3 managed keys). Bucket key disabled, which is fine because it only matters for KMS
- [x] Versioning enabled (Properties, then Bucket Versioning, then Enable)
- [x] Bucket policy `DenyInsecureTransport`: denies any request that isn't HTTPS (`aws:SecureTransport = false`)
- [x] Verified the policy: `aws s3api get-bucket-policy --bucket "$BUCKET" --profile fairscreen --query Policy --output text`
- [x] Wrote `infra/s3/lifecycle.json` (no bucket name, safe to commit) and applied it: `aws s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration file://infra/s3/lifecycle.json --profile fairscreen`
  - Rule 1: delete old (noncurrent) versions after 30 days, abort unfinished multipart uploads after 7 days
  - Rule 2: objects tagged `stage=raw` expire after 1 day (old versions 1 day later), so raw resumes with PII never linger
- [x] Tagged the bucket: `aws s3api put-bucket-tagging --bucket "$BUCKET" --tagging 'TagSet=[{Key=project,Value=fairscreen}]' --profile fairscreen`
- [x] Wrote `infra/s3/bucket-policy.json` (`__BUCKET__` placeholder) and `infra/s3/make_bucket.sh`: one re-runnable script that creates the bucket if missing and applies every setting above, reading the bucket name from `.env`. Wired to `make bucket` in a new `Makefile`; tested, it printed "OPS-11 settings applied"
- [x] Fixed Windows line endings in the Makefile: `sed -i 's/\r$//' Makefile`, checked with `cat -A` (`^M` = CRLF, `^I` = Tab) and `file`
- [x] Added `.gitattributes` (`* text=auto eol=lf`) so Git always stores LF line endings
- [x] Commits: "OPS-11: add S3 lifecycle rules (noncurrent 30d, stage=raw 1d)" and "OPS-11: add idempotent make bucket script"
- [x] Decision: S3 lifecycle filters don't support wildcards, so `screens/*/raw/` can't be matched by prefix. The API will tag raw uploads `stage=raw`, and the lifecycle rule filters on that tag (OPS-11 wording in REQUIREMENTS.md to update)

### Concepts learned
- **Shell variables**: `BUCKET=name` with no spaces. `bucket = name` makes bash look for a command called `bucket`. Use it as `"$BUCKET"`. A new terminal forgets it
- **Placeholders**: `YOUR-BUCKET` in a command must be replaced; AWS answered `NoSuchBucket` when I ran it literally
- **Bucket policy**: JSON rules attached to the bucket. `Deny` beats any `Allow`. `Resource` needs both `arn:aws:s3:::<bucket-name>` (the bucket) and `arn:aws:s3:::<bucket-name>/*` (its objects)
- **SSE-S3**: S3 encrypts every object at rest with keys AWS manages (default since 2023)
- **Versioning**: overwrites and deletes keep the old copy, so mistakes can be undone. It costs storage, which is why rule 1 cleans old versions
- **Lifecycle rules**: S3 deletes objects automatically by age, prefix or tag. A backstop if the worker crashes before deleting raw uploads
- **Tags**: key/value labels on AWS resources (`project=fairscreen`) for cost tracking and cleanup
- **`file://` in the AWS CLI**: reads a parameter from a file, relative to the folder you're in. `find ~/code/fairscreen -name "lifecycle*"` finds a misplaced file
- **nano `.save` files**: leftovers when nano exits without a clean save; safe to delete
- **Idempotent script**: safe to run again and again; each `put-` call just re-sets the same value. `set -euo pipefail` stops at the first error
- **Makefile**: `make bucket` runs a named recipe. Recipe lines must start with a Tab. `.PHONY` means "not a file"
- **CRLF vs LF**: Windows editors may save `\r\n` line endings, which break Linux tools; `cat -A` shows them as `^M`
- **`.gitattributes`**: per-repo Git rules; `* text=auto eol=lf` normalizes line endings for every text file

### Next
- [ ] Update OPS-11 in REQUIREMENTS.md: `stage=raw` tag filter instead of the `screens/*/raw/` prefix
- [ ] Least-privilege IAM identity for the app (OPS-12)
- [ ] Pick a public resume dataset + `DATA_SOURCES.md`, then the ingest script (DATA-01)

## 2026-12-17: Day 2 (continued): AWS setup + settings module

### Done
- [x] Created an AWS account (new AWS experience, signed up with Google; project in `us-east-2` / Ohio)
- [x] Billing safety net first: AWS Budgets, then "Create budget", then the **Zero spend budget** template, with my email for alerts (OPS-10)
- [x] Installed AWS CLI v2 in Ubuntu with Amazon's official installer (not `apt`, whose version is old and lacks `aws login`):
  - `curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"`, `sudo apt install unzip -y`, `unzip awscliv2.zip`, `sudo ./aws/install`, `aws --version`
- [x] Connected the terminal to AWS: `aws login --profile fairscreen`, then copied the link into Chrome, picked my project, allowed access
- [x] Verified: `aws sts get-caller-identity --profile fairscreen` printed my account identity
- [x] Skipped the AWS Agent Toolkit (it lets AI tools control AWS; I write the code myself)
- [x] Created a private S3 bucket in `us-east-2` with `aws s3 mb s3://<bucket-name> --region us-east-2 --profile fairscreen` (OPS-11, partly done)
- [x] Added `pydantic-settings` with `uv add pydantic-settings`
- [x] Wrote `src/fairscreen/config.py` (DATA-12): a `Settings` class that reads `FAIRSCREEN_DATA_URI`, `FAIRSCREEN_AWS_PROFILE`, `FAIRSCREEN_AWS_REGION` from env vars or `.env`, defaulting to the local `data` folder
- [x] Created `.env` (gitignored) with `FAIRSCREEN_DATA_URI=s3://<bucket-name>`
- [x] Tested: `uv run python -c "from fairscreen.config import settings; print(settings.data_uri)"` printed the S3 bucket
- [x] Cleaned up: deleted the AWS installer files (`awscliv2.zip`, `aws/`) that ended up inside `src/fairscreen/`
- [x] Commit: "DATA-12: add env-driven settings and S3 bucket config"

### Concepts learned
- **AWS account vs project (new AWS experience)**: the account signed up via Google; resources live in a "project" tied to a Region.
- **Region**: the physical location of AWS resources. Mine is `us-east-2` (Ohio). Keep everything in one Region.
- **Zero spend budget**: emails you the moment AWS charges even $0.01. Set it up before creating anything.
- **AWS CLI**: the command-line tool to control AWS. **Profile** (`--profile fairscreen`) is a named set of credentials.
- **`aws login`**: browser sign-in, no access keys on disk. Credentials last 12 hours and renew for up to 90 days without signing in again.
- **`aws sts get-caller-identity`**: "who am I?" check for AWS credentials. Never paste its output publicly (it includes the account ID).
- **S3 bucket**: cloud storage for files. Names are globally unique. Public access is blocked by default. Knowing a bucket's name doesn't give access; leaked credentials do.
- **`aws s3 mb`**: "make bucket".
- **pydantic-settings / `BaseSettings`**: reads config from env vars and `.env` with types and defaults. `env_prefix="FAIRSCREEN_"` means field `data_uri` comes from `FAIRSCREEN_DATA_URI`.
- **`.env` file**: local secrets/config, never committed. `config.py` is safe to commit because it holds no secrets.
- **Ubuntu terminal links**: select, then Ctrl+Shift+C to copy (Ctrl+C stops the running command).
- **`git add .`** needs the space; `git add.` is an unknown command. `q` exits git's scrolling viewer (e.g. `git help -a`).
- **Requirement IDs in commits** (e.g. `DATA-12`) link a commit to a requirement in REQUIREMENTS.md.
- Always run `git status` before `git add .` to catch files that shouldn't be committed (`.env`, installers).

### Next
- [ ] Harden the bucket: turn on versioning + default encryption, confirm public access block (OPS-11)
- [ ] Least-privilege IAM identity for the app instead of using my own login (OPS-12)
- [ ] Pick a public resume dataset and record its license in `DATA_SOURCES.md` (DATA-01)
- [ ] Ingest script: download the dataset and upload it to `s3://<bucket>/raw/` (DATA-01)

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
