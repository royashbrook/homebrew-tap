cask "hilltop-home" do
  version "0.16.1,1"
  sha256 "dcb60a47bb313f5607237fea2e8b8011337c5a5ca6ba04c4f421415093a6020a"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-home-#{version.csv.first}-#{version.csv.second}/Hilltop-Home-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Home"
  desc "Build of Hilltop that talks to one private family server"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Home.app"
end
