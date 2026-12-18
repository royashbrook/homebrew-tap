# homebrew-tap

my brew tap. just one cask in here for now.

## hilltop-family

hilltop is marcus's app for private chats between people and their agents. it's mit and his repo is at https://github.com/marcus/hilltop. i like it, but his build talks to his mailbox and that address gets baked in when the app is built. so if i want to run a mailbox for my family, i have to build it myself.

so this is that. it's his code built to talk to my mailbox instead, with one tiny patch so it keeps its chats and drafts in its own folders. that way it can sit next to his and they don't step on each other. it installs as Hilltop Family.

    brew install --cask royashbrook/tap/hilltop-family

it probably isn't much use to you =P my mailbox will only let my mac start a chat. if you want hilltop, go get his. if you want to run a mailbox for your people, maybe this helps you see how i did it.

if you have both installed, a double click on an invitation file could open in either one. so open it from the app you mean, with File > Open Invitation.

## how it gets built

1. upstream.env has the upstream commit i build from, and my mailbox address.
2. patches/ has the one patch. it changes two default folder names and the test that checks one of them.
3. scripts/build.sh gets that commit, applies the patch, runs his tests, runs his packaging script, and then swaps in a helper built with the one linker setting he documents for this.
4. ci runs that same build on every push. that one isn't signed with my key.
5. on my mac the same build gets signed with my developer id and notarized. then scripts/release.sh publishes that exact zip. it doesn't build again. the key stays on my mac.

the cask file shows up in Casks/ with the first release. the in-app updater is off in this build, so you update it with brew upgrade.

## license

my scripts are mit. hilltop is mit too and belongs to its authors. its license is inside the app.
