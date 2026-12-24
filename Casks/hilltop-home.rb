cask "hilltop-home" do
  version "0.15.8,1"
  sha256 "4e51c88523306527ac80d20b3e31b6b5359e34ba15a1f2ce23dbe24abb7d3f36"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-home-#{version.csv.first}-#{version.csv.second}/Hilltop-Home-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Home"
  desc "Build of Hilltop that talks to one private family server"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Home.app"
end
