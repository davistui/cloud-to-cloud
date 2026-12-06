# cloud-to-cloud

**Move your files from one cloud service to another — MEGA, Dropbox, Google Drive, OneDrive, Box, pCloud and 70+ more — without downloading everything to your computer first.**

No coding required. If you can copy and paste a command into Terminal, you can use this.

```
./scripts/transfer.sh mega: "gdrive:MEGA Backup"
```

That one line copies your whole MEGA account into a Google Drive folder, keeps your computer awake while it works, and then checks every file arrived.

---

## Why this exists

Switching cloud providers usually means: download everything to a hard drive, then upload it all again. That's slow, needs lots of free disk space, and ties up your computer for days.

This toolkit streams files **directly** from one service to the other. Nothing is saved to your disk. It's a friendly wrapper around [rclone](https://rclone.org), the excellent open-source tool that does the real work, plus the things you only learn by actually doing a big transfer: how to measure *real* progress, how to stop and resume, how to run it overnight, and what to expect when providers throttle you.

## Two ways to run it

| | **On your computer** (`scripts/transfer.sh`) | **In Google Colab** (`colab/cloud-to-cloud.ipynb`) |
|---|---|---|
| Uses your home internet? | Yes: files pass through your connection | No: runs in Google's cloud |
| Speed limited by | Your **upload** speed | The providers' own limits |
| Can run unattended overnight | ✅ Yes (macOS nightly schedule) | ⚠️ Needs a browser tab open |
| Cost | Free | Free (Colab Pro gives longer sessions) |
| Rules | None | Colab may show a *"may be disallowed"* warning; see the notebook |

**Not sure?** Start with your computer. Use Colab if your upload speed is slow or you don't want your connection busy.

---

## Quick start (macOS or Linux)

### Step 1: Install rclone

**macOS** (with [Homebrew](https://brew.sh)):
```
brew install rclone
```
**Linux:**
```
sudo -v ; curl https://rclone.org/install.sh | sudo bash
```
Windows users: use [WSL](https://learn.microsoft.com/windows/wsl/install), or run the Colab notebook.

### Step 2: Download this toolkit
```
git clone https://github.com/davistui/cloud-to-cloud.git ~/cloud-to-cloud
cd ~/cloud-to-cloud
```
(Or click **Code → Download ZIP** on GitHub and unzip it into your home folder.)

### Step 3: Connect your accounts
Run this once for **each** service (e.g. once for MEGA, once for Google Drive):
```
./scripts/connect.sh
```
Pick the service from the menu. For most services a browser window opens. Sign in and click **Allow**. For MEGA you type your email and password.

See what's connected any time with `./scripts/connect.sh --list`.

### Step 4: Copy
```
./scripts/transfer.sh FROM TO
```
`FROM` and `TO` are an account name, a colon, and optionally a folder:

| You want to copy… | Command |
|---|---|
| All of MEGA into a new Drive folder | `./scripts/transfer.sh mega: "gdrive:MEGA Backup"` |
| One Dropbox folder into Drive | `./scripts/transfer.sh "dropbox:Photos" "gdrive:Photos"` |
| OneDrive into Dropbox | `./scripts/transfer.sh onedrive: "dropbox:From OneDrive"` |

Use quotes whenever a folder name has spaces.

When it finishes, it automatically checks that every file arrived and tells you.

---

## Useful options

| Option | What it does |
|---|---|
| `--stop-at 08:00` | Stop at 8am. Run the same command later to carry on. |
| `--nightly 02:00-08:00` | *(macOS)* Run every night in this window until finished, then stop by itself. |
| `--cancel-nightly` | Cancel a nightly schedule. |
| `--gentle` | Copy fewer files at once. Try this if speeds keep crawling. |
| `--check` | Don't copy; just compare and report what's missing. |

**Check real progress** at any time (from a second Terminal window):
```
./scripts/progress.sh mega: "gdrive:MEGA Backup"
```

**Stop a transfer:** press `Ctrl + C`. Run the same command again later. Files already copied are skipped, so you never start from scratch.

---

## Using Google Colab instead

1. Connect your accounts on your computer (Steps 1–3 above).
2. Export your settings: `./scripts/connect.sh --export` (creates `rclone.conf`).
3. Go to [colab.research.google.com](https://colab.research.google.com) → **File → Upload notebook** → choose `colab/cloud-to-cloud.ipynb`.
4. Run the cells top to bottom and follow the instructions in each one.
5. When you're done, run the clean-up cell and **delete `rclone.conf`** from your computer.

---

## What to expect

Read [docs/LESSONS.md](docs/LESSONS.md) before a big transfer. The short version:

- **It's slower than you'd think, and the speed swings a lot.** Providers throttle. 150 GB can take 1–3 days even in Google's cloud.
- **rclone's progress counter overstates progress.** It counts re-sent data. Use `progress.sh` for the real number.
- **Lots of small files are slow;** big files are fast.
- **Duplicate file names** (common in MEGA) get copied once. The final check tells you.
- **Google Drive:** set up your own *client ID* for big transfers (rclone's shared one is rate-limited and being retired). See [the guide](docs/LESSONS.md#google-drive-use-your-own-client-id).

## Keeping your logins safe

- Your logins are stored **only on your computer**, in rclone's own settings file. This toolkit never sends them anywhere else.
- `rclone.conf` (created by `--export`) contains your logins. **Never share it or commit it.** This repo's `.gitignore` blocks it from git by default.
- **When you're finished:**
  - `./scripts/connect.sh --remove` disconnects an account.
  - Delete any exported `rclone.conf`.
  - Optionally revoke access on the provider's side (Google: *Account → Security → Third-party connections*; Dropbox: *Settings → Connected apps*).
- **Only copy files you have the right to copy.**

## Supported services

Anything [rclone supports](https://rclone.org/overview/), including Google Drive, Dropbox, MEGA, OneDrive, Box, pCloud, iCloud Drive, Amazon S3, Backblaze B2, Proton Drive, SFTP and more. The `connect.sh` menu covers the common ones; choose **"Something else"** for the rest.

## Credits

All the heavy lifting is done by [rclone](https://rclone.org) (MIT licence). This project adds a friendlier front end, scheduling and progress tools, and hard-won practical advice.

## Licence

[MIT](LICENSE). Free to use, change and share.
