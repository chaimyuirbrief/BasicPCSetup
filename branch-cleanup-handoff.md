# Handoff: finish branch cleanup on `chaimyuirbrief/BasicPCSetup`

**For:** a Claude Code session running on a machine with normal push/delete rights to GitHub
(e.g. the Ubuntu 26 server), **not** inside the restricted claude.ai cloud environment.

**Why this handoff exists:** the work below was done in a claude.ai cloud session whose
egress proxy **allows pushing commits but blocks deleting remote branches** (both
`git push --delete` and the REST `DELETE .../git/refs/heads/...` return
`403 — Write access to this GitHub API path is not permitted through this proxy`).
So the commits are already on `main`; only the branch deletions remain, and they must be
done from a session that can delete refs.

---

## Goal

Leave the repo with **only the `main` branch** on the remote. Delete these 5 branches:

| Branch | Remote SHA | Status |
|---|---|---|
| `claude/disable-ipv6-all-adapters-4kd8r0` | `2a002c2` | fully merged into `main` |
| `claude/dreamy-babbage-cvri93` | `8a72bc3` | fully merged into `main` |
| `claude/win11-setup-emoji-ipv6-hebrew` | `b9cdd82` | fully merged into `main` |
| `claude/wizardly-pasteur-bnpxxv` | `f77655d` | fully merged into `main` |
| `fix/print-to-pdf-cmd-parsing` | `d90c5e8` | its one unique commit is **already in `main`** (cherry-picked as `51de5fe`), so deleting loses nothing |

`main` HEAD at handoff time: **`51de5fe`**.

**Nothing is lost by deleting any of these** — the first four have no commits of their own
that aren't in `main`, and the fifth's only commit (the Print-to-PDF fix) was cherry-picked
onto `main`. Verify this yourself before deleting (steps below) rather than taking it on faith.

---

## Steps

Run from a clone of `https://github.com/chaimyuirbrief/BasicPCSetup.git`.

### 1. Get current

```bash
git fetch --prune origin
git checkout main
git pull --ff-only origin main
```

> Note: `main` may have advanced since this handoff (other sessions push to it). That's fine —
> just re-run the safety check in step 2 against the current `main`.

### 2. Safety check — confirm each branch is safe to delete

```bash
for b in \
  claude/disable-ipv6-all-adapters-4kd8r0 \
  claude/dreamy-babbage-cvri93 \
  claude/win11-setup-emoji-ipv6-hebrew \
  claude/wizardly-pasteur-bnpxxv \
  fix/print-to-pdf-cmd-parsing; do
  echo "$b : $(git rev-list --count origin/main..origin/$b) commit(s) not in main"
done
```

- Expect `0` for the four `claude/*` branches.
- For `fix/print-to-pdf-cmd-parsing` you'll likely see `1` — that's commit `d90c5e8`.
  Confirm its content is already in `main` before deleting:

  ```bash
  # Should print nothing (i.e. main's file already matches the branch's fixed version):
  git diff origin/main:"Enable MS Print to PDF.bat" origin/fix/print-to-pdf-cmd-parsing:"Enable MS Print to PDF.bat"
  ```

  If that diff is empty, the fix is in `main` and the branch is safe to delete. If it is
  **not** empty, stop and check with the user before deleting this one.

### 3. Delete the branches

```bash
git push origin --delete \
  claude/disable-ipv6-all-adapters-4kd8r0 \
  claude/dreamy-babbage-cvri93 \
  claude/win11-setup-emoji-ipv6-hebrew \
  claude/wizardly-pasteur-bnpxxv \
  fix/print-to-pdf-cmd-parsing
```

(If you prefer one at a time, split into five `git push origin --delete <branch>` calls.)

### 4. Verify end state

```bash
git ls-remote --heads origin | sed 's#refs/heads/##'
```

Expected: a single line ending in `main`. Done.

---

## Background / context (so you understand what's on `main`)

This repo (`BasicPCSetup`) is a collection of Windows 11 setup scripts. Recent work that is
**already committed to `main`** and needs no further action:

- **`Install WMIC Files.bat`** — upgraded to a self-elevating version: it requests admin via
  UAC, re-launches in 64-bit cmd, has a "damaged copy" guard, tries the official Windows WMIC
  capability (`Add-WindowsCapability ... WMIC~~~~`) first, and only falls back to downloading
  the **missing** files from the repo's `WMIC files/` folder into `C:\Windows\System32\wbem`
  (it skips files already present, which are TrustedInstaller-owned and kept current by Windows
  Update). `.mui`/`.mfl` resources go in the `wbem\en-US` language subfolder. The embedded
  PowerShell payload (after the `:: ---PSPAYLOAD---` marker) is syntax-checked before it runs.
- **`WMIC files/`** — the WMIC/WBEM payload files plus the `.xsl` format files WMIC needs.
- **`Publish-WMIC-Files.ps1`** — run on a machine that still has WMIC and gets Windows Updates;
  it copies the live WMIC files into the repo and pushes, keeping the repo copies fresh.
- **`Enable MS Print to PDF.bat`** — fixed: the old multi-line `powershell -Command "..."` was
  broken (cmd ends the command at the newline), so the feature never actually enabled. Now a
  single working line. **This is the fix from `fix/print-to-pdf-cmd-parsing`, already on `main`.**

The **only** outstanding task is deleting the 5 branches above.
