# MY481 container image

This repository holds the recipe for the container image used in MY481, *Generative AI for
Social Science Research* (LSE, Winter Term 2027). The image is published as:

```
ghcr.io/lse-my481/wt27-image
```

Students do not build it. Each week's repository has a `.devcontainer/` folder that names
one version of the image, and VS Code downloads and starts it.

The commands for building, running, rebuilding and deleting are in `QUICKSTART.md`.

## The files

- `Dockerfile`: the recipe. Each step adds one thing to the image.
- `requirements.txt`: the Python packages installed in the image. An instructor making a
  local venv on a laptop installs from it and from the instructors' image's
  `requirements.txt` together (`_deploy/wt27-image-instructors/README.md`).
- `opencode.json`: opencode's permission rules.
- `opencode-with-key`: a short script installed as the `opencode` command. It gives opencode
  the stored OpenRouter key, then starts it.
- `.github/workflows/publish.yml`: the GitHub Action that builds the image and publishes it
  when a version tag is pushed.
- `QUICKSTART.md`: commands for the teaching team.

## What is in the image

### The system

The image starts from Debian 13 ("trixie") with Python 3.13 (`python:3.13-slim-trixie`). It
adds Git, `curl`, `jq`, `less`, `nano`, `ripgrep`, and Node.js, which opencode needs. The time
zone is London.

### Quarto

Quarto 1.11.9, the same version as on RH's Mac, so that documents render the same way. The
image has no TeX, so Quarto renders to HTML but not to PDF. The instructors' image adds TeX.

### opencode

opencode 2, from the npm package `@opencode/cli`. The `Dockerfile` installs the latest
version at the time of the build, so each published version of the image holds one version
of opencode.

### opencode's permission rules

`opencode.json` is copied to `/etc/opencode/opencode.json`, a path opencode reads by itself.
The file is read-only inside the container. Its rules let opencode edit files, fetch web
pages and run commands without asking, with four exceptions:

- it asks before `git fetch` and `git pull`;
- it may not run `git push` or `git reset --hard`.

These rules are guardrails. They decide what opencode does, and a command run by other
means is not checked against them. The container is the boundary: it sees only the folders
mounted into it. The GitHub key is not in the container, so nothing in
the container can push to GitHub.

Tested 14 Dec 2026 under opencode 2: a settings file in the project or the home folder
does not undo a `deny` in `/etc/opencode/opencode.json`.

### opencode's default model

The same file sets opencode's default model to `openai/gpt-oss-20b`, through OpenRouter. It
is the cheapest model that passed the course's tool-call test (`ADMIN.md`, section 4, in the
course folder). Without a default, opencode starts with the first model on its list, which
can be one of the most expensive. Students can still choose another model inside opencode.

The image also sets `OPENCODE_DISABLE_FREE_MODELS=1`, which hides opencode's own free
models. They need no key, and the course has not checked who makes them (it uses no Chinese
models).

### Python

The course packages are installed in a virtual environment at `/opt/venv`, which is first
on the `PATH`, so `python` and `pip` are the venv's. The venv belongs to `root`, so nothing
running in the container can change it. To add a package, add it to `requirements.txt` and
publish a new version of the image.

PyTorch is installed from PyTorch's CPU-only index. The ordinary Linux build includes
several GB of NVIDIA libraries, which are of no use without an NVIDIA GPU. Its version is
set in the `Dockerfile` and must match `requirements.txt`.

### The user

Everything runs as the user `student` (user ID 1000), not as `root`. The home folder is
`/home/student`. The weekly dev containers set the hostname to `my481`, so the prompt inside
reads `student@my481`. A container started with `docker run` starts in `/work`; VS Code
opens a week's repository in `/workspaces/<repository name>`.

## The OpenRouter key

A container has no system keychain. The image sets the Python package `keyring` to keep
secrets in a plain-text file in the home folder instead (the `PlaintextKeyring` store from
`keyrings.alt`). The home folder is a Docker volume, `my481-student-home`, which outlasts any one
container, so a key stored once with

```bash
keyring set my481 openrouter
```

stays for every later container, every week and every version of the image.

Two programs read it:

- Course code, with `keyring.get_password("my481", "openrouter")`.
- opencode, through `opencode-with-key`. opencode reads its key from the variable
  `OPENROUTER_API_KEY`. If that variable is not set, the script reads the stored key, puts
  it in the variable, and starts opencode. If the variable is set, the script leaves it
  alone, so a key passed in with `docker run -e OPENROUTER_API_KEY` takes precedence.

The file is plain text. Anything running in the container can read it, including opencode
and every command opencode runs. The key has a spending cap and can be revoked. The key is not shown on screen at any step.

## Versions

Each version of the image has a tag: `v1`, `v2`, and so on. A week's repository names the
version it was released with, and keeps that version for the rest of the term. A new
version is used only by weeks released after it. Students' home volume is the same for
every version, so the stored key stays when a later week uses a newer image.

A local build (`docker build -t wt27-image .`) is named `wt27-image`, with no registry and
no tag. It exists only on the computer that built it. The published versions are named
`ghcr.io/lse-my481/wt27-image:v1` and so on, and anyone can download them.

## For instructors: publishing a new version

1. Change the files in this folder, and build and test the image locally (`QUICKSTART.md`).
2. Copy the folder to the repository and commit.
3. Push a new version tag:

   ```bash
   git tag v2
   git push origin v2
   ```

   The GitHub Action builds the image for Intel and AMD computers (Windows, older Macs) and
   for ARM (Apple Silicon Macs), and publishes it as `ghcr.io/lse-my481/wt27-image:v2`. It
   signs in to GitHub's registry with a token GitHub makes for that one run, so no secret is
   stored in the repository.
4. Name the new version in the `.devcontainer/` folder of the next week's template, and on
   any slide that shows the image name.

`make_repo.py`, which is kept out of this repository by `.gitignore`, created the repository
on GitHub and set its settings.

## The instructors' image

The teaching team's image is built on top of this one (`_deploy/wt27-image-instructors` in
the course folder). It adds TeX and the slide fonts, Claude Code, Codex and three Python
packages. Its `Dockerfile` starts from the local build named `wt27-image`, so build this
image first. A change here therefore changes the instructors' image at its next build, and
opencode has the same version and the same rules in both.
