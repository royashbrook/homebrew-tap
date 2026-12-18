cask "hilltop-family" do
  version "0.7.0,2"
  sha256 "bcfc78483bea797454c66927c4924b3ef28acb891caf5a2da7eb611f02b8bb70"

  url "https://github.com/royashbrook/homebrew-tap/releases/download/hilltop-family-#{version.csv.first}-#{version.csv.second}/Hilltop-Family-#{version.csv.first}-#{version.csv.second}.zip"
  name "Hilltop Family"
  desc "Build of Hilltop that talks to one private family mailbox"
  homepage "https://github.com/royashbrook/homebrew-tap"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Hilltop Family.app"
end
