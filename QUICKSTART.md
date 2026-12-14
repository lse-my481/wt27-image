# Quickstart

For the teaching team. Students do not need this page: each week's repository starts the
image for them.

Every command runs in Terminal on your own computer, unless it says "inside the container".
Docker Desktop must be running. `README.md` explains what the image holds and why.

## 1. Build

Go to this folder:

```bash
cd ~/Dropbox/Teaching/MY481-WT27/_deploy/wt27-image
```

Build the image and name it `wt27-image`:

```bash
docker build -t wt27-image .
```

The first build takes several minutes, most of it the Python step. Later builds reuse each
step whose inputs have not changed. A change to a file reruns the step that copies it and
every step after it. A change to `requirements.txt` reruns the Python step. A change to
`opencode.json` or `opencode-with-key` does not, because they are copied after it.

## 2. Run

A shell inside a new container:

```bash
docker run -ti --rm --hostname my481 wt27-image bash
```

Type `exit` to leave. `--rm` deletes the container when you leave. Without it, every run
leaves a stopped container behind. `--hostname my481` makes the prompt inside read
`student@my481`, as in the weekly dev containers. Without it, Docker gives the container a
random name.

A shell with the current folder mounted at `/work`, the folder the container starts in:

```bash
docker run -ti --rm --hostname my481 -v "$(pwd)":/work wt27-image bash
```

The same, with the home volume `my481-student-home` mounted at `/home/student`. The home volume keeps
the stored key, and anything else saved in the home folder, from one container to the
next. Docker creates the volume the first time it is named:

```bash
docker run -ti --rm --hostname my481 -v my481-student-home:/home/student -v "$(pwd)":/work wt27-image bash
```

opencode in place of the shell:

```bash
docker run -ti --rm --hostname my481 -v my481-student-home:/home/student -v "$(pwd)":/work wt27-image opencode
```

Type `/exit` to leave opencode.

## 3. Get the key in

### Stored once, in the home volume

Start a shell with the home volume (section 2). Inside the container, store the key. The
command asks for it and does not show what you type or paste:

```bash
keyring set my481 openrouter
```

Check that it is stored, without showing it. This prints the number of characters:

```bash
keyring get my481 openrouter | wc -c
```

From then on, every container started with `-v my481-student-home:/home/student` has the key. opencode
gets it through the `opencode` command, and course code gets it with
`keyring.get_password("my481", "openrouter")`.

### For one container only

On the Mac, put the key from the Mac's keychain into a variable. Nothing is printed:

```bash
export OPENROUTER_API_KEY="$(security find-generic-password -s my481 -a openrouter -w)"
```

Pass the variable into the container with `-e` and its name:

```bash
docker run -ti --rm --hostname my481 -v "$(pwd)":/work -e OPENROUTER_API_KEY wt27-image opencode
```

opencode uses this variable in place of the stored key. Course code that calls `keyring`
does not read it, and needs the stored key.

### Any other variable

`-e NAME` passes a variable that is set on the Mac. `-e NAME=value` sets it for the
container only. For example, with a made-up variable:

```bash
docker run -ti --rm --hostname my481 -e MY_KEY=abc123 wt27-image bash
```

Inside the container:

```bash
echo $MY_KEY
```

To check that the real key is set inside a container, without showing it:

```bash
[ -n "$OPENROUTER_API_KEY" ] && echo "set" || echo "not set"
```

## 4. Rebuild

After a change to any file in this folder, build again with the same command:

```bash
docker build -t wt27-image .
```

The new image takes the name `wt27-image`. The old one loses its name and stays on disk
(section 5 removes it).

To build every step from scratch:

```bash
docker build --no-cache -t wt27-image .
```

Do this to get a newer opencode. The `Dockerfile` installs the latest opencode, but an
ordinary rebuild reuses the step that installed it, and so keeps the old version.

Containers already running keep the image they started from. Leave them and start new
ones to use the rebuilt image.

## 5. Delete containers, images and the volume

### Containers

List all containers, including stopped ones:

```bash
docker ps -a
```

Remove one by its name or ID (from the list):

```bash
docker rm <name or ID>
```

Remove every stopped container on the computer, from any project:

```bash
docker container prune
```

### Images

List images:

```bash
docker images
```

Remove the course image:

```bash
docker rmi wt27-image
```

Docker refuses if a container, even a stopped one, still uses the image. Remove the
container first. If the instructors' image was built from this one, its own copy stays,
and only the name `wt27-image` goes.

Remove the old images that rebuilding left without a name (shown as `<none>`):

```bash
docker image prune
```

Remove Docker's store of build steps, which rebuilding reuses. The next build takes as long
as the first:

```bash
docker builder prune
```

### The home volume

List volumes:

```bash
docker volume ls
```

Remove the home volume. **This deletes the stored key** and anything else saved in the home
folder of the containers:

```bash
docker volume rm my481-student-home
```

Docker refuses while a container that uses the volume exists. Remove the container first.
