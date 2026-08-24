# siteblock

macOS Chrome blocker for YouTube, X, and Instagram. No sudo.

Unlock is deliberately annoying: 60s wait, a 60s window to start `siteblock off`, an untimed confirmation phrase, then 30 minutes unblocked. One unlock per day, reset 9:00 AM PT. Miss the window or skip the phrase and it stays blocked.

Not admin-proof. It raises the activation energy; it does not survive `launchctl bootout` plus clearing Chrome policies.

## Install

macOS + Chrome.

```bash
git clone https://github.com/cosinechicken/siteblock.git
cd siteblock
./install.sh
```

Restart Chrome once. Then `siteblock status` should say `ON`.

## Use

```bash
siteblock status        # ON / WAITING / UNLOCK WINDOW / OFF, with timers
siteblock request-off   # start the 60s cooling-off
siteblock off           # only during the unlock window; then type the phrase
siteblock on            # block again immediately
```

`request-off` after today's unlock is used will refuse until 9:00 AM PT.

## Uninstall

```bash
./uninstall.sh
```

## How it works

A LaunchAgent writes Chrome's `URLBlocklist` and also serves a PAC file at `http://127.0.0.1:18472/siteblock.pac`. The list is the main block; the PAC is the fallback when another product already owns `URLBlocklist`. State lives in `~/.local/share/siteblock`. No sudo.
