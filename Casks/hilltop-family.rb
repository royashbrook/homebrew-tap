cask "hilltop-family" do
  version "0.7.0,4"
  sha256 "65c93267055c4a440fa326156c018ef14a8faf82b900f0b8ade340e17a35c0f1"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-family-#{version.csv.first}-#{version.csv.second}/Hilltop-Family-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Family"
  desc "Build of Hilltop that talks to one private family mailbox"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Family.app"
end
