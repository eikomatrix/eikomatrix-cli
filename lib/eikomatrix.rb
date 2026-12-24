# frozen_string_literal: true

require "eikomatrix/version"
require "eikomatrix/loss_error"

# The native extension defines Eikomatrix::Matrix, Eikomatrix::LossReport and
# Eikomatrix::LossEntry. Platform gems carry one precompiled extension per Ruby
# ABI under lib/eikomatrix/<major>.<minor>/; a source checkout has it at
# lib/eikomatrix/eikomatrix_ruby.
ruby_abi = RUBY_VERSION.split(".").take(2).join(".")
begin
  require "eikomatrix/#{ruby_abi}/eikomatrix_ruby"
rescue LoadError
  require "eikomatrix/eikomatrix_ruby"
end

require "eikomatrix/validator"
require "eikomatrix/cli"

# The Eikomatrix Matrix Symbol Model and the `eikomatrix` command for matrix
# symbols — QR Code (ISO/IEC 18004), Micro QR Code and rMQR (ISO/IEC 23941).
#
# The format-free 2-D matrix-symbol super-model is the native binding to the
# `eikomatrix` Rust crate:
#
#   matrix = Eikomatrix::Matrix.new(width, height, modules, quiet_zone)
#   matrix.width      # => width in modules
#   matrix.height     # => height in modules
#   matrix.modules    # => row-major array of booleans (true = dark)
#   matrix.quiet_zone # => quiet zone width in modules
#   matrix.module(row, column) # => true / false / nil (out of bounds)
#   matrix.dark?(row, column)  # => true / false (out of bounds is light)
#   matrix.rows       # => array of rows of booleans
#   matrix.to_ascii   # => "#..\n..#\n"
#
# A matrix that cannot be built raises Eikomatrix::LossError, carrying the
# Eikomatrix::LossReport (Eikomatrix::LossEntry#code and #detail).
#
# The symbol decoding lives in the eikomatrix-qr gem (Eikomatrix::Qr); the
# `eikomatrix` command is the command-line layer on top of it:
#
#   eikomatrix validate FILE... [--json]
#   eikomatrix --version
module Eikomatrix
end
