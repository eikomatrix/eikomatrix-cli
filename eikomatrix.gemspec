# frozen_string_literal: true

require_relative "lib/eikomatrix/version"

Gem::Specification.new do |spec|
  spec.name = "eikomatrix"
  spec.version = Eikomatrix::VERSION
  spec.platform = Gem::Platform::RUBY
  spec.authors = ["Ribose Inc."]
  spec.email = ["open.source@ribose.com"]

  spec.summary = "The Eikomatrix Matrix Symbol Model (format-free 2-D matrix-symbol super-model) and the eikomatrix command"
  spec.description = <<~HEREDOC
    The Ruby package of the Eikomatrix Matrix Symbol Model — the format-free
    2-D matrix-symbol super-model (Eikomatrix::Matrix, Eikomatrix::LossReport,
    Eikomatrix::LossEntry) of which QR Code, Micro QR Code and rMQR are
    projections — and the `eikomatrix` command: `eikomatrix validate FILE... [--json]`
    decodes a matrix symbol file (a module-grid text file as
    Eikomatrix::Qr::Code#to_ascii emits) and reports whether it is a valid QR Code,
    Micro QR Code or rMQR symbol.
  HEREDOC

  spec.homepage = "https://github.com/eikomatrix/eikomatrix-ruby"
  spec.license = "BSD-2-Clause"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/eikomatrix/eikomatrix-ruby/tree/main"
  spec.metadata["changelog_uri"] = "https://github.com/eikomatrix/eikomatrix-ruby/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "https://github.com/eikomatrix/eikomatrix-ruby/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  # Rust extension (Magnus)
  spec.extensions = ["ext/eikomatrix_ruby/extconf.rb"]

  spec.files = Dir.chdir(__dir__) do
    (Dir.glob("{lib,exe,ext,sig}/**/*") + %w[
      CHANGELOG.md
      LICENSE
      README.adoc
      Rakefile
      Cargo.toml
      Cargo.lock
      eikomatrix.gemspec
    ]).select { |file| File.file?(file) }
  end
  # Cargo build trees are never gem content.
  spec.files.reject! { |f| f.include?("/target/") || f.start_with?("target/") }
  spec.files.reject! { |f| f.include?("/.rb-sys/") || f.start_with?(".rb-sys/") }
  # Binaries are never tracked in git; a plain `gem build` compiles the
  # extension from the Rust sources.
  spec.files.reject! { |f| f =~ /\.(dll|so|dylib|lib|bundle)\Z/ }
  spec.files.reject! { |f| f =~ %r{\Aext/eikomatrix_ruby/(Makefile|mkmf\.log)\z} }
  spec.bindir = "exe"
  spec.executables = ["eikomatrix"]
  spec.require_paths = ["lib"]

  spec.add_dependency "eikomatrix-qr", ">= 0.1.5"
  # Required to build the Rust extension
  spec.add_dependency "rb_sys", "~> 0.9.39"
end
