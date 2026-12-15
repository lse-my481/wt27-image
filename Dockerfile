# The MY481 student image: Python with the course packages, Quarto, Git,
# opencode, Claude Code and Codex. Published as ghcr.io/lse-my481/wt27-image by the GitHub Action in
# .github/workflows/publish.yml when a version tag (v1, v2, ...) is pushed.
#
# The instructors' image (the private wt27-image-instructors repository) is
# built on top of this one. It adds TeX and the slide fonts, settings that
# turn off Claude Code's and Codex's permission prompts, and three packages
# students do not use. A change here therefore
# changes the instructors' image too, at its next build.

FROM python:3.13-slim-trixie

ENV TZ=Europe/London

# ---------------------------------------------------------------------------- #
# System packages
# ---------------------------------------------------------------------------- #

# nodejs and npm are for opencode. poppler-utils (pdftoppm, pdftotext) lets
# agents and students read PDFs as images or text; tesseract-ocr is the OCR
# program that the pytesseract package calls. unzip, zip, file and tree are
# small tools for archives and for looking at files and folders.
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl git jq less nano procps ripgrep \
      file tree unzip zip poppler-utils tesseract-ocr \
      nodejs npm \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------- #
# Quarto
# ---------------------------------------------------------------------------- #

# Keep in step with the instructors' Quarto, so renders match. 1.11.9 was the latest release
# on 11 Dec 2026. With no TeX in this image, Quarto renders to HTML but not to
# PDF.
ARG QUARTO_VERSION=1.11.9
RUN curl -fsSL -o /tmp/quarto.deb \
      "https://github.com/quarto-dev/quarto-cli/releases/download/v${QUARTO_VERSION}/quarto-${QUARTO_VERSION}-linux-$(dpkg --print-architecture).deb" \
 && dpkg -i /tmp/quarto.deb && rm /tmp/quarto.deb

# ---------------------------------------------------------------------------- #
# opencode
# ---------------------------------------------------------------------------- #

# "latest" means whatever was current when the image was built. Each version
# tag of the image therefore fixes one version of opencode.
RUN npm install -g @opencode/cli \
 && npm cache clean --force

# ---------------------------------------------------------------------------- #
# Python: the course requirements
# ---------------------------------------------------------------------------- #

# The venv is owned by root, so nothing inside the container can change it.
# Add packages to requirements.txt and publish a new version.
#
# torch first, from PyTorch's CPU-only index: on Linux, the PyPI build comes
# with several GB of NVIDIA CUDA libraries, useless without an NVIDIA GPU.
# --no-deps here, so its ordinary dependencies come from PyPI in the next
# step. Keep the version in step with requirements.txt.
COPY requirements.txt /tmp/requirements.txt
RUN python -m venv /opt/venv \
 && /opt/venv/bin/python -m pip install --no-cache-dir --no-deps \
      --index-url https://download.pytorch.org/whl/cpu torch==2.15.0 \
 && /opt/venv/bin/python -m pip install --no-cache-dir -r /tmp/requirements.txt

# ---------------------------------------------------------------------------- #
# opencode's permission rules
# ---------------------------------------------------------------------------- #

# Permission rules for Git commands (see opencode.json). opencode loads this
# path by itself. The file is read-only. Tested 14 Dec 2026 under opencode 2:
# a settings file in the project or the home folder does not undo a `deny`
# here. These lines come after the Python step so that a change to the rules
# does not rerun it.
#
# The same file sets the default model to openai/gpt-oss-20b through
# OpenRouter: the cheapest model that passed the course's tool-call test.
# Without it, opencode picks the first model on its
# list, which can be one of the most expensive.
COPY --chmod=0444 opencode.json /etc/opencode/opencode.json
# COPY --chmod also gives the directory it creates mode 0444, which `student`
# cannot look inside. Make it searchable; the file stays read-only.
RUN chmod 0755 /etc/opencode

# Hide opencode's own free models. They need no key, and the course has not
# checked who makes them (it uses no Chinese models).
ENV OPENCODE_DISABLE_FREE_MODELS=1

# ---------------------------------------------------------------------------- #
# Claude Code and Codex
# ---------------------------------------------------------------------------- #

# Students sign in to each with their own account (RH): the course key is not
# used. "latest" means whatever was current when the image was built.
# This step comes after the Python step so that adding it does not rerun that.
RUN npm install -g @anthropic-ai/claude-code @openai/codex \
 && npm cache clean --force

# The same four Git rules as opencode's, in read-only system files that a
# student's own settings cannot undo. Claude Code reads managed settings from
# /etc/claude-code; Codex reads requirements.toml (rules) and config.toml
# (defaults) from /etc/codex. The instructors' image replaces these with its own.
COPY --chmod=0444 claude-managed-settings.json /etc/claude-code/managed-settings.json
COPY --chmod=0444 codex-requirements.toml /etc/codex/requirements.toml
COPY --chmod=0444 codex-config.toml /etc/codex/config.toml
# COPY --chmod also gives the directories it creates mode 0444. Make them
# searchable; the files stay read-only.
RUN chmod 0755 /etc/claude-code /etc/codex

# ---------------------------------------------------------------------------- #
# The OpenRouter key
# ---------------------------------------------------------------------------- #

# A container has no system keychain, so `keyring` is set to keep secrets in a
# file in the home folder (keyrings.alt, in requirements.txt). The home folder
# is a named volume, so a key stored once with
#
#   keyring set my481 openrouter
#
# stays across sessions, weeks and versions of this image. The file is plain
# text: anything running in the container can read it.
ENV PYTHON_KEYRING_BACKEND=keyrings.alt.file.PlaintextKeyring

# The `opencode` command becomes a short script that gives opencode the stored
# key and then starts the real program. /opt/my481/bin is first on the PATH.
COPY --chmod=0555 opencode-with-key /opt/my481/bin/opencode
RUN chmod 0755 /opt/my481 /opt/my481/bin

ENV PATH="/opt/my481/bin:/opt/venv/bin:${PATH}" \
    QUARTO_PYTHON=/opt/venv/bin/python \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    MPLBACKEND=Agg

# ---------------------------------------------------------------------------- #
# The user
# ---------------------------------------------------------------------------- #

# Named `student` so that the prompt inside the container (student@my481)
# says whose container it is. The instructors' image renames this user to
# `instructor`, with the same user ID.
RUN useradd --create-home --shell /bin/bash --uid 1000 student
USER student
WORKDIR /work
