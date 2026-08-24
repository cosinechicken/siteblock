#!/bin/sh
set -u

BASE="${HOME}/.local/share/siteblock"
STATE="$BASE/state"
PUBLIC="$BASE/status"
SPOOL="$BASE/requests"
INTERVAL=5

PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
umask 077


current_period() {
  h=$(TZ=America/Los_Angeles date +%H)
  if [ "$h" -lt 9 ]; then
    TZ=America/Los_Angeles date -v-1d +%Y-%m-%d
  else
    TZ=America/Los_Angeles date +%Y-%m-%d
  fi
}
next_reset_label() {
  h=$(TZ=America/Los_Angeles date +%H)
  if [ "$h" -lt 9 ]; then
    echo 'today 9:00 AM PT'
  else
    echo 'tomorrow 9:00 AM PT'
  fi
}
boot_id() {
  sysctl -n kern.boottime 2>/dev/null | awk -F'[ ,=]+' '{ for (i=1; i<=NF; i++) if ($i == "sec") { print $(i+1); exit } }'
}
getv() { awk -F= -v k="$1" '$1==k { sub(/^[^=]*=/, ""); print; exit }' "$STATE" 2>/dev/null; }
write_state() {
  t="$STATE.tmp.$$"
  {
    printf 'MODE=%s\n' "$MODE"
    printf 'BOOT=%s\n' "$BOOT"
    printf 'UNLOCK_AT=%s\n' "$UNLOCK_AT"
    printf 'WINDOW_END=%s\n' "$WINDOW_END"
    printf 'OFF_UNTIL=%s\n' "$OFF_UNTIL"
    printf 'DAILY_USED=%s\n' "$DAILY_USED"
    printf 'PHRASE=%s\n' "$PHRASE"
    printf 'REQUEST_ID=%s\n' "$REQUEST_ID"
    printf 'LAST_ID=%s\n' "$LAST_ID"
    printf 'LAST_RESULT=%s\n' "$LAST_RESULT"
  } > "$t"
  chmod 600 "$t"
  mv -f "$t" "$STATE"
}
publish_mode() {
  mkdir -p "$BASE/www"
  t="$BASE/www/mode.tmp.$$"
  printf 'MODE=%s\n' "$MODE" > "$t"
  chmod 644 "$t"
  mv -f "$t" "$BASE/www/mode"
}
write_public() {
  t="$PUBLIC.tmp.$$"
  {
    printf 'MODE=%s\n' "$MODE"
    printf 'BOOT=%s\n' "$BOOT"
    printf 'UNLOCK_AT=%s\n' "$UNLOCK_AT"
    printf 'WINDOW_END=%s\n' "$WINDOW_END"
    printf 'OFF_UNTIL=%s\n' "$OFF_UNTIL"
    printf 'DAILY_USED=%s\n' "$DAILY_USED"
    printf 'PHRASE=%s\n' "$PHRASE"
    printf 'REQUEST_ID=%s\n' "$REQUEST_ID"
    printf 'LAST_ID=%s\n' "$LAST_ID"
    printf 'LAST_RESULT=%s\n' "$LAST_RESULT"
  } > "$t"
  chmod 644 "$t"
  mv -f "$t" "$PUBLIC"
  publish_mode
}
load_state() {
  MODE=$(getv MODE); BOOT=$(getv BOOT); UNLOCK_AT=$(getv UNLOCK_AT)
  WINDOW_END=$(getv WINDOW_END); OFF_UNTIL=$(getv OFF_UNTIL); PHRASE=$(getv PHRASE); REQUEST_ID=$(getv REQUEST_ID)
  DAILY_USED=$(getv DAILY_USED)
  LAST_ID=$(getv LAST_ID); LAST_RESULT=$(getv LAST_RESULT)
  case "$MODE" in ON|PENDING|CONFIRMING|OFF) ;; *) MODE=ON ;; esac
  case "$UNLOCK_AT" in ''|*[!0-9]*) UNLOCK_AT=0 ;; esac
  case "$WINDOW_END" in ''|*[!0-9]*) WINDOW_END=0 ;; esac
  case "$OFF_UNTIL" in ''|*[!0-9]*) OFF_UNTIL=0 ;; esac
}
reset_on() {
  MODE=ON; BOOT="$CURRENT_BOOT"; UNLOCK_AT=0; WINDOW_END=0; OFF_UNTIL=0; PHRASE=''; REQUEST_ID=''
}
PAC_PORT=18472
ensure_pac_server() {
  mkdir -p "$BASE/www"
  if [ -f "$BASE/siteblock.pac" ]; then
    cp -f "$BASE/siteblock.pac" "$BASE/www/siteblock.pac"
  fi
  if lsof -nP -iTCP:"$PAC_PORT" -sTCP:LISTEN 2>/dev/null | grep -q python; then
    return 0
  fi
  (cd "$BASE/www" && /usr/bin/python3 -m http.server "$PAC_PORT" --bind 127.0.0.1) >/dev/null 2>&1 &
}
apply_url_blocklist() {
  defaults write com.google.Chrome URLBlocklist -array \
    youtube.com "*.youtube.com" youtu.be "*.youtu.be" \
    youtube-nocookie.com "*.youtube-nocookie.com" youtubekids.com "*.youtubekids.com" \
    googlevideo.com "*.googlevideo.com" ytimg.com "*.ytimg.com" \
    youtubei.googleapis.com youtube.googleapis.com youtubeembeddedplayer.googleapis.com \
    x.com "*.x.com" twitter.com "*.twitter.com" t.co "*.t.co" \
    twimg.com "*.twimg.com" twttr.com "*.twttr.com" \
    pscp.tv "*.pscp.tv" periscope.tv "*.periscope.tv" \
    instagram.com "*.instagram.com" cdninstagram.com "*.cdninstagram.com"
}
enable_browser_block() {
  ensure_pac_server
  defaults write com.google.Chrome DnsOverHttpsMode -string off
  defaults write com.google.Chrome BuiltInDnsClientEnabled -bool false
  defaults write com.google.Chrome ProxyMode -string pac_script
  defaults write com.google.Chrome ProxyPacUrl -string "http://127.0.0.1:${PAC_PORT}/siteblock.pac"
  apply_url_blocklist
}
disable_browser_block() {
  defaults delete com.google.Chrome ProxyMode >/dev/null 2>&1 || true
  defaults delete com.google.Chrome ProxyPacUrl >/dev/null 2>&1 || true
  defaults delete com.google.Chrome DnsOverHttpsMode >/dev/null 2>&1 || true
  defaults delete com.google.Chrome BuiltInDnsClientEnabled >/dev/null 2>&1 || true
  defaults delete com.google.Chrome URLBlocklist >/dev/null 2>&1 || true
}
reblock() {
  reset_on
  enable_browser_block
}
valid_request_file() {
  f=$1
  [ -f "$f" ] || return 1
  [ "$(stat -f '%HT' "$f" 2>/dev/null)" = 'Regular File' ] || return 1
  [ "$(stat -f '%Su' "$f" 2>/dev/null)" = "$CLIENT_USER" ] || return 1
  bytes=$(wc -c < "$f" | tr -d ' ')
  [ "$bytes" -le 2048 ] 2>/dev/null
}
request_value() { awk -F= -v k="$2" '$1==k { sub(/^[^=]*=/, ""); print; exit }' "$1" 2>/dev/null; }
process_request() {
  f=$1
  valid_request_file "$f" || { rm -f "$f"; return; }
  cmd=$(request_value "$f" COMMAND); rb=$(request_value "$f" BOOT)
  rid=$(request_value "$f" ID); answer=$(request_value "$f" PHRASE)
  case "$rid" in ''|*[!A-Za-z0-9._-]*) rm -f "$f"; return ;; esac
  [ "$rb" = "$CURRENT_BOOT" ] || { LAST_ID=$rid; LAST_RESULT='REJECTED: boot identity changed'; rm -f "$f"; write_state; write_public; return; }
  now=$(date +%s)
  LAST_ID=$rid
  case "$cmd" in
    on)
      reset_on; LAST_ID=$rid; LAST_RESULT='OK: blocking is ON'; enable_browser_block
      ;;
    request-off)
      period=$(current_period)
      if [ "$DAILY_USED" = "$period" ]; then
        LAST_RESULT="REJECTED: daily unlock already used; next reset $(next_reset_label)"
      elif [ "$MODE" = ON ]; then
        UNLOCK_AT=$((now + 60)); WINDOW_END=$((UNLOCK_AT + 60))
        PHRASE="TURN OFF SITEBLOCK $rid"; REQUEST_ID=$rid; MODE=PENDING
        LAST_RESULT='OK: cooling-off started'
      else
        LAST_RESULT="REJECTED: current mode is $MODE"
      fi
      ;;
    off-begin)
      if [ "$MODE" = PENDING ] && [ "$now" -ge "$UNLOCK_AT" ] && [ "$now" -lt "$WINDOW_END" ]; then
        MODE=CONFIRMING
        LAST_RESULT='OK: siteblock off started; type the confirmation phrase'
      elif [ "$MODE" = CONFIRMING ]; then
        LAST_RESULT='OK: confirmation already open'
      elif [ "$MODE" != PENDING ]; then LAST_RESULT='REJECTED: no pending unlock request'
      elif [ "$now" -lt "$UNLOCK_AT" ]; then LAST_RESULT='REJECTED: cooling-off is not complete'
      else reset_on; LAST_ID=$rid; LAST_RESULT='REJECTED: unlock window expired'
      fi
      ;;
    off)
      if [ "$MODE" = CONFIRMING ] && [ "$answer" = "$PHRASE" ]; then
        MODE=OFF; UNLOCK_AT=0; WINDOW_END=0; OFF_UNTIL=$((now + 1800)); DAILY_USED=$(current_period); PHRASE=''; REQUEST_ID=''
        LAST_RESULT='OK: blocking is OFF for 30 minutes'; disable_browser_block
      elif [ "$MODE" = PENDING ] && [ "$now" -ge "$UNLOCK_AT" ] && [ "$now" -lt "$WINDOW_END" ] && [ "$answer" = "$PHRASE" ]; then
        MODE=OFF; UNLOCK_AT=0; WINDOW_END=0; OFF_UNTIL=$((now + 1800)); DAILY_USED=$(current_period); PHRASE=''; REQUEST_ID=''
        LAST_RESULT='OK: blocking is OFF for 30 minutes'; disable_browser_block
      elif [ "$MODE" = CONFIRMING ]; then LAST_RESULT='REJECTED: confirmation phrase did not match exactly'
      elif [ "$MODE" != PENDING ]; then LAST_RESULT='REJECTED: no pending unlock request'
      elif [ "$now" -lt "$UNLOCK_AT" ]; then LAST_RESULT='REJECTED: cooling-off is not complete'
      elif [ "$now" -ge "$WINDOW_END" ]; then reset_on; LAST_ID=$rid; LAST_RESULT='REJECTED: unlock window expired'
      else LAST_RESULT='REJECTED: confirmation phrase did not match exactly'
      fi
      ;;
    *) LAST_RESULT='REJECTED: unknown command' ;;
  esac
  rm -f "$f"
  write_state; write_public
}

mkdir -p "$BASE" "$SPOOL"
ensure_pac_server
CLIENT_USER=$(id -un)
CURRENT_BOOT=$(boot_id)
[ -n "$CURRENT_BOOT" ] || exit 1
MODE=ON; BOOT=''; UNLOCK_AT=0; WINDOW_END=0; OFF_UNTIL=0; DAILY_USED=''; PHRASE=''; REQUEST_ID=''; LAST_ID=''; LAST_RESULT=''
[ -f "$STATE" ] && load_state
now=$(date +%s)
period=$(current_period)
case "$LAST_RESULT" in
  *'OFF for 30 minutes'*|*'30-minute unlock'*)
    [ -n "$DAILY_USED" ] || DAILY_USED=$period
    ;;
esac
if [ "$MODE" = OFF ]; then
  DAILY_USED=$period
fi
if [ "$MODE" = OFF ]; then
  case "$OFF_UNTIL" in
    ''|0)
      OFF_UNTIL=$((now + 1800))
      LAST_RESULT='OFF: 30-minute unlock started'
      write_state
      write_public
      ;;
  esac
fi
if [ "$MODE" = OFF ] && [ "$OFF_UNTIL" -gt 0 ] && [ "$now" -ge "$OFF_UNTIL" ]; then
  reblock; LAST_RESULT='ON: 30-minute unlock expired'
fi
if [ "$BOOT" != "$CURRENT_BOOT" ]; then
  if [ "$MODE" != OFF ]; then
    reset_on
    LAST_RESULT='ON after boot'
    write_state
    enable_browser_block
  else
    BOOT="$CURRENT_BOOT"
    LAST_RESULT='OFF after boot'
    write_state
  fi
fi
write_public

while :; do
  CURRENT_BOOT=$(boot_id)
  if [ "$BOOT" != "$CURRENT_BOOT" ]; then
    if [ "$MODE" != OFF ]; then
      reset_on
      LAST_RESULT='ON after boot'
      write_state
      enable_browser_block
    else
      BOOT="$CURRENT_BOOT"
      LAST_RESULT='OFF after boot'
      write_state
    fi
  fi
  now=$(date +%s)
  if [ "$MODE" = PENDING ] && [ "$now" -ge "$WINDOW_END" ]; then
    reset_on; LAST_RESULT='ON: unlock window expired'; write_state; write_public
  fi
  if [ "$MODE" = OFF ] && [ "$OFF_UNTIL" -gt 0 ] && [ "$now" -ge "$OFF_UNTIL" ]; then
    reblock; LAST_RESULT='ON: 30-minute unlock expired'; write_state; write_public
  fi
  for f in "$SPOOL"/request.*; do [ -e "$f" ] && process_request "$f"; done
  if [ "$MODE" = ON ] || [ "$MODE" = PENDING ] || [ "$MODE" = CONFIRMING ]; then enable_browser_block >/dev/null 2>&1 || true; fi
  write_public
  sleep "$INTERVAL"
done
