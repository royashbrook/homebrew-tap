cask "hilltop-family" do
  version "0.7.0,1"
  sha256 "89ec1249085295bce2206e466543ee8b007e6a7c4ebb0829d253a11be4339202"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-family-#{version.csv.first}-#{version.csv.second}/Hilltop-Family-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Family"
  desc "Build of Hilltop that talks to one private family mailbox"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Family.app"
end
