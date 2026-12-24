#!/usr/bin/env ruby
# frozen_string_literal: true

# Installed-gem smoke test: runs AFTER `gem install pkg/eikomatrix-*.gem`
# (never from the source tree). Verifies the native extension loads and the
# Matrix Symbol Model constructs, reads modules, and reports losses.

require "eikomatrix"

matrix = Eikomatrix::Matrix.new(3, 2, [true, false, false, false, false, true], 2)
abort "FAIL: expected width 3, got #{matrix.width}" unless matrix.width == 3
abort "FAIL: expected height 2, got #{matrix.height}" unless matrix.height == 2
abort "FAIL: expected quiet zone 2, got #{matrix.quiet_zone}" unless matrix.quiet_zone == 2
abort "FAIL: expected module(1, 2) true" unless matrix.module(1, 2) == true
abort "FAIL: expected to_ascii" unless matrix.to_ascii == "#..\n..#\n"

begin
  Eikomatrix::Matrix.new(0, 1, [])
  abort "FAIL: expected Eikomatrix::LossError"
rescue Eikomatrix::LossError => e
  abort "FAIL: expected empty-matrix" unless e.report.entries.first.code == "empty-matrix"
end

puts "PASS: eikomatrix #{Eikomatrix::VERSION} native extension loaded " \
     "(#{matrix.width}x#{matrix.height})"
