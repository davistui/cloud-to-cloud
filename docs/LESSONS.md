# Lessons from real transfers

Practical notes from moving ~175 GB (MEGA → Google Drive and Dropbox → Google Drive). Read this before you start a big one. It'll save you some surprises.

## 1. Plan for days, not hours

Real-world averages from one transfer, running in Google Colab (so home internet wasn't a factor):

| Transfer | Size | Files | Average speed | Took |
|---|---|---|---|---|
| Dropbox → Google Drive | 26 GB | ~8,900 | ~1.5–5 MB/s | ~7 hours |
| MEGA → Google Drive | 150 GB | ~970 | ~0.5–5 MB/s (bursts to 20+) | ~2.5 days of run time |

The speed swung between **0.3 MB/s and 23 MB/s** within the same day. This is the providers throttling, not your setup. Nothing you do locally changes it much.

**Rule of thumb:** budget **1 GB every 5–20 minutes**, and treat anything faster as a bonus.

## 2. Your home internet only matters if you run it on your computer

- **On your computer:** every file is downloaded and then uploaded through your connection, so your **upload** speed is the limit. (A typical 50 Mbps upload ≈ 6 MB/s ≈ 20 GB an hour at best.) Your household will notice. Uploads that max out your connection make browsing and video calls laggy.
- **In Colab:** files go provider → Google directly. Your Mac is just a window onto it (we measured ~0.03 Mbps of actual traffic). Streaming at home won't slow it down, and it won't slow anyone at home.

## 3. Don't trust the progress counter. Measure both sides.

rclone's "X GB / Y GB" line counts **every byte sent, including retries**. When a connection drops mid-file, it re-sends, and the counter keeps climbing. In one transfer it said **207 GB transferred** when only **105 GB** had actually landed, and the "total" crept from 143 GB to 271 GB as it went.

Use `./scripts/progress.sh FROM TO` (or cell 4 in the notebook). It measures what's really in the destination. Run it an hour apart: the difference is your true speed.

Also ignore the ETA. It's based on the last 30 seconds, so it swings from "22 minutes" to "22 years".

## 4. Many small files are slow; big files are fast

Services limit **requests per second**, not just bandwidth. 9,000 small photos takes far longer per GB than 10 large videos. Expect the file count to move unevenly. That's normal.

If speeds stay terrible for hours, try `--gentle` (fewer files at once). It doesn't always help, but it costs nothing. Already-copied files are never re-sent.

## 5. Stopping and resuming is safe

`Ctrl + C`, `--stop-at`, a laptop going to sleep, a Colab disconnect: none of these lose progress. Run the same command again and rclone skips everything already copied. Only the few files that were mid-transfer start over.

Good patterns:
- `--stop-at 08:00`: run in the evening and have it stop before the household needs the internet.
- `--nightly 02:00-08:00` *(macOS)*: set it and forget it until it's done.

## 6. Keep the computer awake

`transfer.sh` keeps your Mac or Linux machine awake **while it's copying**. For nightly runs, your Mac must already be awake at the start time:
```
sudo pmset repeat wakeorpoweron MTWRFSU 01:55:00
```
(Cancel later with `sudo pmset repeat cancel`.) Keep laptops plugged in. macOS also blocks scheduled jobs from reading your **Desktop, Documents and Downloads** folders, so keep this toolkit in your home folder (e.g. `~/cloud-to-cloud`).

## 7. Colab specifics

- **The "may be disallowed" warning:** Colab's FAQ lists restricted activities (file hosting, torrents, crypto mining and so on). Copying between your own accounts isn't listed, but isn't clearly allowed either. It's your call; the on-your-computer route has no such risk.
- **"Runtime disconnected due to inactivity"** often only disconnects *the page*. The background copy keeps running. Click **Reconnect** and check progress before assuming it stopped.
- A runtime can be **fully reset** (after many hours, or if you delete it). Then you re-upload `rclone.conf` and start the copy again. It skips what's done.
- Paid Colab gives longer sessions, but they're still not unlimited.

## 8. Duplicate file names

Some services (notably **MEGA**) allow two files with the **same name in the same folder**. Most others don't. rclone copies one and logs `Duplicate object found in source - ignoring`. The final check then reports, for example, "968 matching files" when the source had 972.

Usually the duplicates are identical re-uploads. If it matters, open that folder on the original service and compare sizes before deleting anything there.

## 9. The final check compares sizes, not contents

When the two services use different fingerprint (hash) types, which is common, the check can only compare **file sizes**. That catches missing and truncated files, but not silent corruption. Spot-check a few files by opening them before you cancel the old service.

## Google Drive: use your own client ID

When you connect Google Drive, rclone uses a **shared** Google app by default. It's heavily rate-limited (everyone uses it), and rclone has announced it's being retired, so one day it will simply stop working.

Making your own takes about 10 minutes and is free. Follow rclone's guide: <https://rclone.org/drive/#making-your-own-client-id>. Then run `./scripts/connect.sh`, choose Google Drive, and paste the client ID and secret when asked. (If you already connected Drive, remove it first with `./scripts/connect.sh --remove`.)

## 10. Before you cancel the old service

1. The final check says **0 differences** (duplicates aside).
2. You've opened a handful of files from the new location, especially big archives and videos.
3. You've noted the old service's renewal date and cancelled before it.
4. You've cleaned up your logins (see *Keeping your logins safe* in the README).
