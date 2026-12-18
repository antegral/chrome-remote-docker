# Chrome Remote Desktop 컨테이너

Debian 13(Trixie)에 GNOME, XFCE, XFCE Terminal, Google Chrome, Chrome Remote Desktop(CRD), 한글 표시용 Noto CJK 글꼴과 공식 ChatGPT Linux 프리뷰 앱을 설치합니다. CRD는 컨테이너 안에서 GNOME X11 데스크톱을 기본으로 실행합니다. Google이 공식 지원하는 Docker 배포 구성은 아닙니다.

ChatGPT 앱은 처음에 직접 로그인해야 합니다. `./data/Desktop/chatgpt.desktop`에 저장한 바로가기는 컨테이너를 재생성해도 유지됩니다.

## 설치 및 실행

Docker Engine과 Docker Compose v2가 설치된 `linux/amd64` 서버에서 실행합니다. 이미지를 빌드할 때 Google과 OpenAI의 설치 패키지를 내려받습니다.

```sh
git clone https://github.com/antegral/chrome-remote-docker.git
cd chrome-remote-docker
docker compose up -d --build
```

처음 실행할 때는 [Google 계정 등록](#최초-google-계정-등록)이 끝날 때까지 컨테이너가 대기합니다.

- `./data`를 사용자 `desktop`의 홈 `/home/desktop`에 마운트합니다. 문서, Chrome 프로필과 CRD 등록 정보가 컨테이너 재생성 후에도 유지됩니다.
- 사용자 UID/GID는 `1000:1000`입니다. 시작할 때 홈의 소유권을 맞추며, 빈 홈에만 기본 파일을 복사합니다.
- hostname은 `crd-desktop`으로 고정합니다. CRD가 hostname으로 등록 파일을 선택하므로 등록 후 변경하지 않습니다.
- 외부에 공개하는 포트는 없습니다. CRD 연결에 필요한 외부 HTTPS 및 STUN/UDP 통신은 허용되어야 합니다.
- `./data`에는 인증 정보가 포함되므로 공개하거나 커밋하지 않습니다. 백업할 때도 비밀정보로 취급합니다.

## 최초 Google 계정 등록

1. 접속에 사용할 PC의 브라우저에서 [헤드리스 설정](https://remotedesktop.google.com/headless)을 열고 Google 계정으로 로그인해 승인합니다. 컨테이너의 Chrome에는 로그인할 필요가 없습니다.
2. Linux 명령의 `--code` 값을 아래 명령에 넣고 이 프로젝트 폴더에서 실행합니다. 코드는 일회성이며 만료되면 새로 발급합니다.

```sh
docker compose exec --user desktop desktop \
  /opt/google/chrome-remote-desktop/start-host \
  --code='GOOGLE_ONE_TIME_CODE' \
  --redirect-url='https://remotedesktop.google.com/_/oauthredirect' \
  --name='crd-desktop' \
  --no-start
```

3. 터미널에서 접속용 PIN을 입력합니다. PIN을 명령 인자, 이미지 또는 Compose 파일에 넣지 않습니다.
4. 등록 파일이 생성되면 실행 중인 컨테이너가 자동으로 CRD를 시작합니다. `--no-start`는 등록 도구의 systemd 자동 시작을 막고, 컨테이너의 entrypoint가 프로세스를 관리하도록 합니다.
5. <https://remotedesktop.google.com/access>에서 `crd-desktop`을 선택하고 PIN으로 접속합니다.

이후에는 `./data`를 유지하면 컨테이너를 재생성해도 Google 계정에 다시 등록할 필요가 없습니다.

## 운영

```sh
docker compose logs -f desktop
docker compose stop
docker compose up -d
```

XFCE로 돌아가려면 `./data/.chrome-remote-desktop-session`에 다음 한 줄을 저장한 뒤 `docker compose restart desktop`을 실행합니다.

```sh
exec /etc/X11/Xsession /usr/bin/xfce4-session
```

GNOME으로 돌아가려면 위에서 만든 파일을 삭제하고 같은 명령으로 재시작합니다. 데스크톱을 바꿔도 CRD 등록 정보와 사용자 데이터는 유지됩니다.

CRD 등록을 다시 해야 한다면 기존 서비스를 먼저 정지하고, 위 등록 명령의 `docker compose exec --user desktop desktop` 부분을 `docker compose run --rm --no-deps --user desktop --entrypoint /opt/google/chrome-remote-desktop/start-host desktop`으로 바꿉니다. 이때 중복되는 `/opt/google/chrome-remote-desktop/start-host` 경로는 제거하고 나머지 인자는 유지합니다. 등록이 끝나면 `docker compose up -d`로 시작합니다. 실행 중 재등록은 기존 CRD를 정지시키므로 피합니다.

보안 업데이트는 이미지를 다시 빌드해 적용합니다. 홈 밖의 컨테이너 변경은 재생성 시 사라집니다.

```sh
docker compose build --pull --no-cache
docker compose up -d
```

## 보안 설정

CRD와 데스크톱은 일반 사용자로 실행합니다. `privileged`, `SYS_ADMIN`, 호스트 디스플레이 및 Docker 소켓 공유를 사용하지 않습니다. `seccomp-chrome.json`은 [Moby 기본 정책](https://github.com/moby/profiles/blob/6fe7deb1b9fb7c0397a4593480d7d22b9ee8caef/seccomp/default.json)에 [Playwright에서 안내하는 namespace 허용](https://playwright.dev/docs/docker)을 추가합니다. Docker의 기본 syscall 차단은 유지하면서 Chrome 샌드박스에 필요한 `clone`, `setns`, `unshare`를 허용합니다. 이 세 호출의 허용 범위는 Docker 기본값보다 넓습니다. `--no-sandbox`나 `seccomp=unconfined`는 사용하지 않습니다.

Moby에서 가져온 seccomp 정책의 라이선스는 [LICENSE.moby](LICENSE.moby)를 참고합니다.

공식 설치 및 네트워크 요구 사항: <https://support.google.com/chrome/answer/1649523?hl=en#linux-crd>
