class Devdock < Formula
  desc "Native macOS Developer Workspace & Project Command Center"
  homepage "https://github.com/sahsisunny/devdock"
  url "https://github.com/sahsisunny/devdock/archive/refs/tags/v1.0.1.tar.gz"
  sha256 "TODO_RUN_SCRIPTS_UPDATE_FORMULA_SH_WITH_RELEASE_VERSION"
  license "MIT"

  depends_on :macos
  depends_on xcode: ["16.0", :build]

  def install
    ENV["CODESIGN_IDENTITY"] = "-"
    system "./scripts/build-app.sh", "release", version.to_s, "1"
    prefix.install "dist/DevDock.app"
  end

  def caveats
    <<~EOS
      To link DevDock into your Applications folder:
        ln -sf "#{opt_prefix}/DevDock.app" /Applications/DevDock.app
    EOS
  end

  test do
    assert_predicate prefix/"DevDock.app/Contents/MacOS/DevDock", :exist?
    system "codesign", "--verify", "--deep", "--strict", prefix/"DevDock.app"
  end
end
