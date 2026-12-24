# frozen_string_literal: true

require "rb_sys/extensiontask"

gemspec = defined?(GEMSPEC) ? GEMSPEC : Gem::Specification.load(
  File.expand_path("../eikomatrix.gemspec", __dir__)
)

RbSys::ExtensionTask.new("eikomatrix_ruby", gemspec) do |ext|
  ext.lib_dir = "lib/eikomatrix"
end
