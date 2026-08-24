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

If `chrome://policy` shows `URLBlocklist` Source = Cloud, Chrome will ignore our list. Load the unpacked extension once: `chrome://extensions` → Developer mode → Load unpacked → `~/.local/share/siteblock/extension`.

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

A LaunchAgent writes Chrome's `URLBlocklist` when it can, serves a PAC at `http://127.0.0.1:18472/siteblock.pac`, and publishes ON/OFF at `http://127.0.0.1:18472/mode`. On a managed Chrome profile, load the unpacked extension so blocking does not depend on Cloud policy. State lives in `~/.local/share/siteblock`. No sudo.
