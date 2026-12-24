#!/bin/bash
set -e

echo "Xfce Desktop 및 LightDM 자동 로그인 설정 시작"

echo "[1/5] Xfce Desktop 관련 패키지 설치"
sudo apt update
sudo DEBIAN_FRONTEND=noninteractive apt install -y \
    xfce4 \
    xfce4-terminal \
    xfce4-whiskermenu-plugin \
    xfce4-pulseaudio-plugin \
    xfce4-power-manager \
    xfce4-notifyd \
    pavucontrol \
    fonts-noto-core \
    greybird-gtk-theme \
    elementary-xfce-icon-theme \
    xubuntu-default-settings

echo "[2/5] LightDM을 기본 디스플레이 매니저로 지정하고 설치"
echo "lightdm shared/default-x-display-manager select lightdm" | sudo debconf-set-selections
sudo DEBIAN_FRONTEND=noninteractive apt install -y lightdm

# lightdm이 이미 설치된 상태에서 GDM 등을 쓰고 있었다면 위 설치만으로는 기본값이 바뀌지 않는다.
if [ "$(cat /etc/X11/default-display-manager 2>/dev/null)" != "/usr/sbin/lightdm" ]; then
    echo "  - 기본 디스플레이 매니저를 LightDM으로 변경합니다."
    sudo DEBIAN_FRONTEND=noninteractive dpkg-reconfigure lightdm
    echo "/usr/sbin/lightdm" | sudo tee /etc/X11/default-display-manager > /dev/null
    sudo ln -sf /lib/systemd/system/lightdm.service /etc/systemd/system/display-manager.service
    sudo systemctl daemon-reload
fi

echo "[3/5] LightDM 자동 로그인 설정 (${USER} / Xubuntu)"

# user-session=xfce(순정 Xfce 세션)로 로그인하면 XDG_CONFIG_DIRS에
# /etc/xdg/xdg-xubuntu가 포함되지 않아 xubuntu-default-settings가 제공하는
# 배경화면/패널 등 기본값을 못 찾는다. 반드시 xubuntu 세션으로 로그인해야 한다.
XUBUNTU_SESSION_FILE="/usr/share/xsessions/xubuntu.desktop"
if [ ! -f "${XUBUNTU_SESSION_FILE}" ]; then
    echo "오류: ${XUBUNTU_SESSION_FILE}이 없습니다. xubuntu-default-settings 설치를 확인한 뒤 다시 실행하세요." >&2
    exit 1
fi

AUTOLOGIN_FILE="/etc/lightdm/lightdm.conf.d/50-autologin.conf"
DESIRED_AUTOLOGIN="[Seat:*]
autologin-user=${USER}
autologin-user-timeout=0
user-session=xubuntu"

sudo mkdir -p /etc/lightdm/lightdm.conf.d

# 다른 lightdm 설정 파일에 이미 autologin-user가 지정돼 있으면 충돌을 피하기 위해 중단한다.
CONFLICTS="$(sudo grep -l '^autologin-user=' /etc/lightdm/lightdm.conf /etc/lightdm/lightdm.conf.d/*.conf 2>/dev/null | grep -vx "${AUTOLOGIN_FILE}" || true)"
if [ -n "${CONFLICTS}" ]; then
    echo "오류: 다음 파일에 이미 autologin-user 설정이 있어 자동으로 덮어쓰지 않습니다:" >&2
    for f in ${CONFLICTS}; do
        echo "  - ${f}:" >&2
        sudo grep '^autologin-user=' "${f}" | sed 's/^/      /' >&2
    done
    echo "위 설정을 직접 확인하고 정리한 뒤 다시 실행하세요." >&2
    exit 1
fi

if [ -f "${AUTOLOGIN_FILE}" ] && [ "$(sudo cat "${AUTOLOGIN_FILE}")" = "${DESIRED_AUTOLOGIN}" ]; then
    echo "  - ${AUTOLOGIN_FILE}이 이미 원하는 내용으로 설정되어 있어 건너뜁니다."
else
    if [ -f "${AUTOLOGIN_FILE}" ]; then
        BACKUP_FILE="${AUTOLOGIN_FILE}.bak.$(date +%Y%m%d%H%M%S)"
        echo "  - 기존 ${AUTOLOGIN_FILE}을 ${BACKUP_FILE}로 백업합니다."
        sudo cp -a "${AUTOLOGIN_FILE}" "${BACKUP_FILE}"
    fi
    printf '%s\n' "${DESIRED_AUTOLOGIN}" | sudo tee "${AUTOLOGIN_FILE}" > /dev/null
fi

echo "[4/5] 시간대 Asia/Seoul, 한글 입력기 패키지"
if [ "$(timedatectl show -p Timezone --value 2>/dev/null)" != "Asia/Seoul" ]; then
    sudo timedatectl set-timezone Asia/Seoul
fi
echo "  - 시간대: $(timedatectl show -p Timezone --value 2>/dev/null)"
sudo DEBIAN_FRONTEND=noninteractive apt install -y ibus ibus-hangul im-config

echo "[5/5] 설정 확인"
cat "${AUTOLOGIN_FILE}"

echo "Xfce Desktop / LightDM 자동 로그인 설정 완료"
echo "재부팅하면 ${USER} 계정으로 자동 로그인되어 Xubuntu 세션이 시작되고,"
echo "그 세션 안에서 Sunshine 사용자 서비스도 함께 시작됩니다."
