# <img src="./.res/icon/icon.png" align="left" width="42" style="padding-right:15px"> KeptAwake

*KeepingYouAwake* is a small menu bar utility for macOS that can prevent your Mac from entering sleep mode for a predefined duration or as long as it is activated. *KeptAwake* is a personal fork that also stops the screen saver and screen lock while it's active. For the original app, visit the [*KeepingYouAwake* project site](https://keepingyouawake.app/).

## Added Features

- **Disable the screen saver** *(Settings › Advanced)*. The screen saver, and the password lock that follows it, never starts while KeptAwake is active. Your normal screen saver and lock settings apply again as soon as it's deactivated

## Compatibility

| macOS | Version to use |
|---|---|
| 12 Monterey and newer, Apple Silicon and Intel | Latest *KeptAwake* |
| 11 Big Sur, 10.15 Catalina, 10.14 Mojave, 10.13 High Sierra | [KeepingYouAwake 1.6.8](https://github.com/newmarcel/KeepingYouAwake/releases/tag/1.6.8) |
| 10.12 Sierra | [KeepingYouAwake 1.6.2](https://github.com/newmarcel/KeepingYouAwake/releases/tag/1.6.2) |
| 10.11 El Capitan, 10.10 Yosemite | [KeepingYouAwake 1.5.2](https://github.com/newmarcel/KeepingYouAwake/releases/tag/1.5.2) |

The releases for macOS 11 and older are the original app, without this fork's changes.

## Downloads

<!-- Quick Reference -->

### macOS

<table border="0">
<tbody>
<tr>
<td align="center" valign="top"><a href="https://github.com/fosterbarnes/KeepingYouAwake/releases/latest"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/macAppArm.svg" width="180" height="auto" alt="macOS Apple Silicon app"/></a></td>
<td align="center" valign="top"><a href="https://github.com/fosterbarnes/KeepingYouAwake/releases/latest"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/macAppIntel.svg" width="180" height="auto" alt="macOS Intel app"/></a></td>
</tr>
</tbody>
</table>

<!-- End Quick Reference -->

The official website, Homebrew cask and upstream releases install the original KeepingYouAwake, without these changes. Installing KeptAwake keeps an existing KeepingYouAwake setup: settings and automation links (`keepingyouawake:///`) carry over.

### Build it yourself

Needs Xcode and [PowerShell 7](https://github.com/PowerShell/PowerShell) (`brew install powershell`).

| Script | What it does |
|---|---|
| `.scripts/.run.ps1` | Builds Debug and runs it in place of the installed app. `q` quits, `r` rebuilds and restarts |
| `.scripts/build.ps1` | Runs the tests and builds Release. `-Install` replaces `/Applications/KeptAwake.app`, `-SkipTests` skips the tests |
| `.scripts/prePush.ps1` | Tests, builds, and zips the app into `publish/` |
| `.scripts/push.ps1` | Commits everything with the message from `buildNotes.txt` (or a passed one) and pushes the current branch |
| `.scripts/pushRelease.ps1` | Tags the current commit and publishes a GitHub release with the zip from `publish/`, titled from `buildNotes.txt` |
| `.scripts/agentPush.ps1` | Non-interactive `prePush` + `push` for agents, run only when asked to push |

<img src="./Extras/Screenshot@2x.jpg" width="500" />

## How does it work?

The app is a small wrapper around Apple's `caffeinate` command line utility. All current versions of macOS ship with this tool by default. You can read the manual page [here](https://web.archive.org/web/20140604153141/https://developer.apple.com/library/mac/documentation/Darwin/Reference/ManPages/man8/caffeinate.8.html).

### Does it work on a MacBook with a closed lid?

No. Because of _(sensible)_ macOS limitations and out of thermal considerations, KeepingYouAwake will only prevent sleep on desktop Macs and portable Macs with an open lid.

### Does it prevent the screen saver and screen lock?

Not by default. `caffeinate` keeps the display awake, but the screen saver still starts after the idle time set in *System Settings › Lock Screen*, and if a password is required after the screen saver begins, your Mac locks.

Enable *Settings › Advanced › Disable the screen saver* to stop this while KeptAwake is active. The app then periodically tells macOS that the user is active, which resets the idle timer. Your normal screen saver and lock settings apply again as soon as KeptAwake is deactivated. This setting has no effect when *Allow the display to sleep* is enabled, and a change takes effect the next time the app is activated.

## Is this dangerous?

This utility will not harm your Mac because it is based on an official command line tool by Apple. **BUT** I cannot guarantee anything, so use this tool **AT YOUR OWN RISK**.

## Inspired by Caffeine

*KeepingYouAwake* is inspired by *[Caffeine](https://web.archive.org/web/20240625031548/https://www.lightheadsw.com/caffeine/)* from *Lighthead Software*. I used it for many years, but sadly it hasn't been updated in a while. Eventually in 2014 I decided to build a replacement for myself that was optimized for macOS Yosemite and used the [`caffeinate`](https://web.archive.org/web/20140604153141/https://developer.apple.com/library/mac/documentation/Darwin/Reference/ManPages/man8/caffeinate.8.html) command line tool under the hood.

## Contribution Guidelines

If you plan to contribute to the project, I recommend taking a look at the [Contribution Guidelines](./CONTRIBUTING.md). These should cover common questions and will be updated over time.

## License

Everything in this project is licensed under the [MIT license](http://opensource.org/licenses/MIT). Provided image assets are also covered by this license.

*Although it's not required please do not redistribute forked versions of the app with the same name and icon. Thanks!*
