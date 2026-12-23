# frozen_string_literal: true

require "eikomatrix/version"
require "eikomatrix/validator"
require "eikomatrix/cli"

# The `eikomatrix` command for matrix symbols — QR Code (ISO/IEC 18004),
# Micro QR Code and rMQR (ISO/IEC 23941) — and its Ruby umbrella gem.
#
#   eikomatrix validate FILE... [--json]
#   eikomatrix --version
#
# The symbol decoding lives in the eikomatrix-qr gem (Eikomatrix::Qr); this
# gem is the command-line layer on top of it.
module Eikomatrix
end
