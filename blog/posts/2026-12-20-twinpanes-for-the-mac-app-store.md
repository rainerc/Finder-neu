---
title: TwinPanes for the Mac App Store
date: 2026-12-20
lang: en
summary: Alongside the direct version, I'm preparing an edition for the Mac App Store. What it does differently and what comes next.
tags: News, App Store
translation: twinpanes-fuer-den-mac-app-store
---
TwinPanes is going to be available in two ways: as before, directly from this website, and also in the Mac App Store. The App Store version now runs on my Mac, and it has passed its first big test.

## Why a separate version?

Apps from the App Store run in a "sandbox". They may only open the folders you explicitly allow. For most apps that's no problem, but for a file manager it is: its whole point is to go everywhere.

That's why the App Store version asks for your disk on first launch. You choose "Macintosh HD" once, and TwinPanes remembers it. You allow external drives and network shares the same way.

## What works, what's missing?

I tested everything that is tricky in a sandbox. Network drives, SFTP and FTP, search, archives and the Stash all work in the App Store version too.

Some things aren't allowed in the sandbox or don't fit the App Store rules. These features stay with the direct version:

- the command line below the panes and buttons with shell commands
- running commands in Terminal ("Open Terminal here" is meant to stay)
- the Finder's Get Info window (TwinPanes has its own)
- changing owners and tags with an administrator password
- showing the Trash in the app, putting items back and emptying it. Moving items to the Trash works, and you open it from the Dock as usual.

The two versions keep separate settings and favorites. If you switch from one to the other, you set them up again.

## What does this mean for the direct version?

It stays and keeps all its features. Both editions are built from the same source code, so new features benefit both, as far as the sandbox allows.

The test paid off for the direct version as well. It turned up bugs that were in both editions: password-protected ZIP files couldn't be extracted, and SFTP login with a password didn't work. Both are fixed. In addition, double-clicking an archive now extracts it right next to it, as in the Finder.

## What's next?

The App Store version is meant to be available for testing during the beta via TestFlight, Apple's way of distributing test versions. After that, Apple still has to review the app. So I'll only name a date once it's certain.

Which version would you choose, and why? Feel free to tell me in the [forum](https://forum.twinpanes.com/).
