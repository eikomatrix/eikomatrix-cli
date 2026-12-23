# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# Eikomatrix::Qr::Code.from_ascii (the matrix-grid decode API the validator
# builds on) ships in eikomatrix-qr 0.1.5, which is not on RubyGems yet:
# build the gem from its repository until the release is out, then drop this
# override (the gemspec already requires >= 0.1.5).
gem "eikomatrix-qr", git: "https://github.com/eikomatrix/eikomatrix-qr-ruby", branch: "main"

gem "rake", "~> 13.0"
gem "rspec", "~> 3.0"
