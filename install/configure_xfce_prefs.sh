#!/bin/bash
# Xfce 사용자 기본 설정 (원격 접속용 워크스테이션)
#   1. 화면 보호기(ScreenSaver)·화면 잠금 끄기
#   2. 전원 관리자의 디스플레이 관리(DPMS·화면 끄기) 끄기
#   3. IBus 입력기: 한글(Hangul)만 등록, English(xkb:us::eng) 제거
#      - 한/영 전환은 Hangul 엔진 안에서 한/영 키 또는 Ctrl+Space
#   (시간대 Asia/Seoul 은 시스템 설정이라 install_desktop.sh 에서 적용)
#
# Xfce 세션 안에서 실행해야 xfconf/gsettings 가 적용된다.
# copy_files.sh 가 ~/.local/bin/configure-xfce-prefs.sh 로 복사하고 로그인 때마다 자동 실행되도록 등록한다.
#   - 설정값(1~3)은 버전 마커 기준으로 한 번만 적용 → 사용자가 나중에 바꾼 값은 유지
#   - X 서버 자체 화면 꺼짐(xset)은 로그인 때마다 끈다 (재부팅 후 기본값으로 돌아가기 때문)
# 다시 적용하려면: rm ~/.config/xfce4/.krinfra-prefs-v2 후 재로그인 (또는 세션 터미널에서 이 스크립트 실행)
set -u

marker_file="$HOME/.config/xfce4/.krinfra-prefs-v2"
autostart_dir="$HOME/.config/autostart"

# 로그인 때마다: X 서버 화면 보호기/DPMS 끄기 (Sunshine 원격 화면이 꺼지지 않도록)
if [ -n "${DISPLAY:-}" ] && command -v xset >/dev/null 2>&1; then
    xset s off 2>/dev/null || true
    xset s noblank 2>/dev/null || true
    xset -dpms 2>/dev/null || true
fi

if [ -f "$marker_file" ]; then
    exit 0
fi

if ! command -v xfconf-query >/dev/null 2>&1 || [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    echo "Xfce 세션이 실행 중이 아니어서 다음 로그인 때 적용합니다."
    exit 0
fi

set_property() {
    local channel="$1" property="$2" type="$3" value="$4"
    if xfconf-query -c "$channel" -p "$property" >/dev/null 2>&1; then
        xfconf-query -c "$channel" -p "$property" -s "$value"
    else
        xfconf-query -c "$channel" -p "$property" -n -t "$type" -s "$value"
    fi
}

hide_autostart() {
    # /etc/xdg/autostart 항목을 사용자 단위로 끈다 (Hidden=true 덮어쓰기)
    local name="$1"
    if [ -f "/etc/xdg/autostart/$name" ]; then
        mkdir -p "$autostart_dir"
        printf '[Desktop Entry]\nType=Application\nName=%s\nHidden=true\n' "${name%.desktop}" > "$autostart_dir/$name"
    fi
}

echo "[1/3] 화면 보호기·화면 잠금 끄기"
set_property xfce4-screensaver /saver/enabled bool false
set_property xfce4-screensaver /lock/enabled bool false
set_property xfce4-session /shutdown/LockScreen bool false
set_property xfce4-power-manager /xfce4-power-manager/lock-screen-suspend-hibernate bool false
for f in xfce4-screensaver.desktop light-locker.desktop xscreensaver.desktop; do
    hide_autostart "$f"
done
pkill -u "$USER" -x xfce4-screensaver 2>/dev/null || true
pkill -u "$USER" -x light-locker 2>/dev/null || true

echo "[2/3] 전원 관리자 디스플레이 관리 끄기"
set_property xfce4-power-manager /xfce4-power-manager/dpms-enabled bool false
# 타입은 xfce4-power-manager 정의를 따른다 (blank-* = int, dpms-* = uint)
for p in blank-on-ac blank-on-battery; do
    set_property xfce4-power-manager "/xfce4-power-manager/$p" int 0
done
for p in dpms-on-ac-sleep dpms-on-ac-off dpms-on-battery-sleep dpms-on-battery-off; do
    set_property xfce4-power-manager "/xfce4-power-manager/$p" uint 0
done

echo "[3/3] IBus: Hangul 만 사용 (English 제거)"
if command -v gsettings >/dev/null 2>&1 && gsettings list-schemas 2>/dev/null | grep -qx org.freedesktop.ibus.general; then
    gsettings set org.freedesktop.ibus.general preload-engines "['hangul']"
    gsettings set org.freedesktop.ibus.general engines-order "['hangul']"
    gsettings set org.freedesktop.ibus.general use-system-keyboard-layout true
    # 한/영 전환 키: 한/영 키 + Ctrl+Space (기본값 Shift+Space 대신)
    hangul_schema=org.freedesktop.ibus.engine.hangul
    if gsettings list-keys "$hangul_schema" 2>/dev/null | grep -qx switch-keys; then
        gsettings set "$hangul_schema" switch-keys 'Hangul,Control+space'
    else
        echo "  ibus-hangul 전환 키 설정(switch-keys)을 찾지 못해 건너뜁니다."
    fi
    # IBus 전체 단축키가 Ctrl+Space 를 먼저 가로채지 않도록 제외
    triggers="$(gsettings get org.freedesktop.ibus.general.hotkey triggers 2>/dev/null || true)"
    case "$triggers" in
        *"<Control>space"*) gsettings set org.freedesktop.ibus.general.hotkey triggers "['<Super>space']" ;;
    esac
    if pgrep -u "$USER" -x ibus-daemon >/dev/null 2>&1; then
        ibus engine hangul 2>/dev/null || true
        ibus restart 2>/dev/null || true
    fi
else
    echo "  IBus 설정 스키마가 없어 건너뜁니다 (ibus-hangul 설치 확인)."
fi

mkdir -p "$(dirname "$marker_file")"
touch "$marker_file"
echo "Xfce 사용자 설정 적용 완료"
