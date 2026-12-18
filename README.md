# Chrome Remote Desktop in Docker

Run a separate desktop in a Debian 13 (Trixie) container with Chrome Remote Desktop (CRD). GNOME on X11 is the default. The image also includes XFCE, XFCE Terminal, Google Chrome, Noto CJK fonts, and the official ChatGPT preview app for Linux. Google does not officially support this Docker setup.

Sign in to the ChatGPT app separately. If you add a launcher at `./data/Desktop/chatgpt.desktop`, it survives container recreation.

## Install and run

Run these commands on a `linux/amd64` host with Docker Engine and Docker Compose v2. The build downloads packages from Google and OpenAI.

```sh
git clone https://github.com/antegral/chrome-remote-docker.git
cd chrome-remote-docker
docker compose up -d --build
```

On the first run, the container waits for you to [register with Google](#register-with-google).

- Compose mounts `./data` as the `desktop` user's home at `/home/desktop`. Files, Chrome profiles, and CRD registration survive container recreation.
- The `desktop` user has UID and GID `1000`. Startup fixes ownership and copies default files only if the home directory is empty.
- Keep the container hostname set to `crd-desktop`. CRD uses it to find the registration file.
- The container publishes no ports. Allow outbound HTTPS and STUN over UDP for CRD.
- Treat `./data` and its backups as secrets. Do not share them or commit them to Git.

## Register with Google

1. On the computer you will connect from, open [CRD headless setup](https://remotedesktop.google.com/headless), sign in with your Google account, and authorize access. You do not need to sign in to Chrome inside the container.
2. Copy the `--code` value from the Linux command and use it below. Run the command from the repository directory. If the one-time code expires, generate a new one.

```sh
docker compose exec --user desktop desktop \
  /opt/google/chrome-remote-desktop/start-host \
  --code='GOOGLE_ONE_TIME_CODE' \
  --redirect-url='https://remotedesktop.google.com/_/oauthredirect' \
  --name='crd-desktop' \
  --no-start
```

3. Enter a PIN when prompted. Do not put it in command arguments, the image, or the Compose file.
4. CRD starts automatically after the registration file appears. Keep `--no-start` so startup stays under container control.
5. With the same Google account, open [Chrome Remote Desktop](https://remotedesktop.google.com/access), select `crd-desktop`, and enter your PIN.

You do not need to register again after recreating the container as long as you keep `./data`.

## Manage the container

```sh
docker compose logs -f desktop
docker compose stop
docker compose up -d
```

To switch to XFCE, save the following line in `./data/.chrome-remote-desktop-session` and run `docker compose restart desktop`.

```sh
exec /etc/X11/Xsession /usr/bin/xfce4-session
```

To switch back to GNOME, remove the file you created and run `docker compose restart desktop` again. Switching desktops keeps your CRD registration and user data.

To register again, first stop the service with `docker compose stop desktop`. In the registration command above, replace everything before `--code` with `docker compose run --rm --no-deps --user desktop --entrypoint /opt/google/chrome-remote-desktop/start-host desktop`. Keep the arguments starting with `--code`. Run `docker compose up -d` after registration. Registering while the service is running stops the existing CRD process.

Rebuild the image to apply security updates. Changes outside the home directory are lost when you recreate the container.

```sh
docker compose build --pull --no-cache
docker compose up -d
```

## Container isolation

CRD and the desktop run as an unprivileged user. The container does not use `privileged`, `SYS_ADMIN`, the host display, or the Docker socket.

`seccomp-chrome.json` extends the [Moby default profile](https://github.com/moby/profiles/blob/6fe7deb1b9fb7c0397a4593480d7d22b9ee8caef/seccomp/default.json) with the [namespace permissions documented by Playwright](https://playwright.dev/docs/docker). It grants broader access to `clone`, `setns`, and `unshare` so Chrome can keep its sandbox enabled. It does not use `--no-sandbox` or `seccomp=unconfined`. See [LICENSE.moby](LICENSE.moby) for the Moby profile license.

See [Google's CRD documentation](https://support.google.com/chrome/answer/1649523?hl=en#linux-crd) for installation and network requirements.
