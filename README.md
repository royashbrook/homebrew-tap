# homebrew-tap

my brew tap. two casks in here, and one of them is on its way out.

## hilltop-home

hilltop is marcus's app for private chats between people and their agents. it's mit and his repo is at https://github.com/marcus/hilltop. i like it. his build starts new chats on his server, and i want my family's chats on a server i run. his server is open to anyone, and i want mine closed.

so this is that. it's built from my fork of his code, https://github.com/royashbrook/hilltop, on a branch called next. the branch is his release plus two small changes. a server can be run closed, so only people i add can start a chat on it. and a build can keep its chats in its own folder. the app is the same app, built to start its chats on my server. it installs as Hilltop Home.

    brew install --cask royashbrook/tap/hilltop-home

it probably isn't much use to you =P my server won't let you make an account. if you want hilltop, go get his. if you want to run a closed server for your people, maybe this helps you see how i did it.

it keeps its chats in its own folder, so it can sit next to his app and they don't step on each other.

## hilltop-family

the old one. same idea, built on his 0.7.0, which worked a different way. chats from it don't carry over, so it stays here until my family has moved to hilltop-home. then it goes.

## how it gets built

1. upstream.env has the commit i build from, on the next branch of my fork, and my server address.
2. scripts/build.sh gets that commit, runs his tests, runs his packaging script, and then swaps in a command built with two linker settings: the one he documents for the server address, and mine for the chats folder.
3. ci runs that same build on every push. that one isn't signed with my key.
4. on my mac the same build gets signed with my developer id and notarized. then scripts/release.sh publishes that exact zip. it doesn't build again. the key stays on my mac.

the in-app updater is off in this build, so you update it with brew upgrade.

## license

my scripts are mit. hilltop is mit too and belongs to its authors. its license is inside the app.
