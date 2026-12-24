# frozen_string_literal: true

require_relative "lib/eikomatrix/version"

Gem::Specification.new do |spec|
  spec.name = "eikomatrix"
  spec.version = Eikomatrix::VERSION
  spec.authors = ["Ribose Inc."]
  spec.email = ["open.source@ribose.com"]

  spec.summary = "The eikomatrix command: validate matrix symbol files (QR Code, Micro QR Code, rMQR)"
  spec.description = <<~HEREDOC
    The eikomatrix umbrella gem and command: `eikomatrix validate FILE... [--json]`
    decodes a matrix symbol file (a module-grid text file as
    Eikomatrix::Qr::Code#to_ascii emits) and reports whether it is a valid QR Code,
    Micro QR Code or rMQR symbol.
  HEREDOC

  spec.homepage = "https://github.com/eikomatrix/eikomatrix-cli-ruby"
  spec.license = "BSD-2-Clause"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/eikomatrix/eikomatrix-cli-ruby/tree/main"
  spec.metadata["changelog_uri"] = "https://github.com/eikomatrix/eikomatrix-cli-ruby/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "https://github.com/eikomatrix/eikomatrix-cli-ruby/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.chdir(__dir__) do
    Dir.glob("{lib,exe}/**/*").select { |file| File.file?(file) } + %w[
      CHANGELOG.md
      LICENSE
      README.adoc
      eikomatrix.gemspec
    ]
  end
  spec.bindir = "exe"
  spec.executables = ["eikomatrix"]
  spec.require_paths = ["lib"]

  spec.add_dependency "eikomatrix-qr", ">= 0.1.5"
end
