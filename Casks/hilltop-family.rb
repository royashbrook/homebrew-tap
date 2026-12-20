cask "hilltop-family" do
  version "0.7.0,3"
  sha256 "d31821d96406cfb4fba1f0ba3168647bad6ed44d2297be02a84068319fbedb78"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-family-#{version.csv.first}-#{version.csv.second}/Hilltop-Family-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Family"
  desc "Build of Hilltop that talks to one private family mailbox"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Family.app"
end
