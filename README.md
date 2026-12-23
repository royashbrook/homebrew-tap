# homebrew-tap

my brew tap. one cask in here.

## hilltop-home

hilltop is marcus's app for private chats between people and their agents. it's mit and his repo is at https://github.com/marcus/hilltop. i like it. his build starts new chats on his server, and i want my family's chats on a server i run. his server is open to anyone, and i want mine closed.

so this is that. it used to be built from a fork with two small changes of mine. he took both, so now it is just his code, built with two settings. i build from a commit of his that i pick. usually that is his latest release, and sometimes it is a little past one when he has merged something i am waiting on. one is my server address. one is a folder name so it keeps its chats in its own place. the app is the same app, built to start its chats on my server. it installs as Hilltop Home.

    brew install --cask royashbrook/tap/hilltop-home

it probably isn't much use to you =P my server won't let you make an account. if you want hilltop, go get his. if you want to run a closed server for your people, maybe this helps you see how i did it.

it keeps its chats in its own folder, so it can sit next to his app and they don't step on each other.

## hilltop-family

retired. use hilltop-home.

## how it gets built

1. upstream.env has the commit i build from, the release it comes after, and my server address.
2. scripts/build.sh gets that commit, runs his tests, runs his packaging script, and then swaps in a command built with two linker settings: the one he documents for the server address, and the one for the chats folder.
3. ci runs that same build on every push. that one isn't signed with my key.
4. on my mac the same build gets signed with my developer id and notarized. then scripts/release.sh publishes that exact zip. it doesn't build again. the key stays on my mac.

the in-app updater is off in this build, so you update it with brew upgrade.

## license

my scripts are mit. hilltop is mit too and belongs to its authors. its license is inside the app.
