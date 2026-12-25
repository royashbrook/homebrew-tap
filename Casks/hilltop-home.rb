cask "hilltop-home" do
  version "0.16.2,1"
  sha256 "3c19e5b04bcaf0531bfe06daaf158a76c93c157bfd84eda01ba77fbb54e8e3f2"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-home-#{version.csv.first}-#{version.csv.second}/Hilltop-Home-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Home"
  desc "Build of Hilltop that talks to one private family server"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Home.app"
end
