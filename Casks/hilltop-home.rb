cask "hilltop-home" do
  version "0.15.5,1"
  sha256 "f71fc4a3354a2d8bb1ec807fbd88be50123deb8780be0568da36551a92b0ee11"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-home-#{version.csv.first}-#{version.csv.second}/Hilltop-Home-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Home"
  desc "Build of Hilltop that talks to one private family server"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Home.app"
end
