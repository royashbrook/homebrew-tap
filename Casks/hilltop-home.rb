cask "hilltop-home" do
  version "0.15.9,1"
  sha256 "ac979833e733622ffc9918d1214c5022681379575c86865ee84e27d891962af4"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-home-#{version.csv.first}-#{version.csv.second}/Hilltop-Home-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Home"
  desc "Build of Hilltop that talks to one private family server"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Home.app"
end
