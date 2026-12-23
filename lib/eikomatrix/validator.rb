# frozen_string_literal: true

require "eikomatrix/qr"

module Eikomatrix
  # Validates matrix symbol files for the `eikomatrix` command.
  #
  # A matrix symbol file is a module-grid text file as
  # `Eikomatrix::Qr::Code#to_ascii` emits: one line per row, `#` dark and
  # `.` light. `validate_text` rebuilds the symbol with
  # `Eikomatrix::Qr::Code.from_ascii` — the symbol family, version,
  # error-correction level and mask are read from the grid's format and
  # version information — and decodes it.
  module Validator
    PNG_SIGNATURE = "\x89PNG\r\n\x1A\n".b.freeze

    # The decoded metadata and payload of a valid symbol.
    Symbol = Struct.new(
      :kind, :version, :error_level, :mask, :width, :height, :quiet_zone,
      :payload, :eci, :fnc1, :structured_append,
      keyword_init: true
    )

    # The outcome of validating one file: `status` is `:valid`, `:invalid`
    # or `:error`; `symbol` is set when valid and `error` when not.
    class Result
      attr_reader :status, :symbol, :error

      def initialize(status:, symbol: nil, error: nil)
        @status = status
        @symbol = symbol
        @error = error
      end

      def valid?
        status == :valid
      end

      # The process exit code this result contributes: 0 valid, 1 invalid,
      # 2 error.
      def exit_code
        case status
        when :valid then 0
        when :invalid then 1
        else 2
        end
      end
    end

    module_function

    # Validates one matrix symbol file on disk.
    def validate_file(path)
      bytes = begin
        File.binread(path)
      rescue SystemCallError => e
        return Result.new(status: :error, error: e.message)
      end
      validate_bytes(bytes)
    end

    # Validates the bytes of one matrix symbol file: a module-grid text
    # file, or a PNG projection (not decoded by this gem yet).
    def validate_bytes(bytes)
      data = bytes.b
      if data.start_with?(PNG_SIGNATURE)
        return invalid("PNG input is not supported yet: pass a module-grid text file")
      end

      text = data.dup.force_encoding(Encoding::UTF_8)
      return invalid("not a matrix symbol: expected a module-grid text file") unless text.valid_encoding?

      validate_text(text)
    end

    # Validates the text of a module-grid text file.
    def validate_text(text)
      code = Eikomatrix::Qr::Code.from_ascii(text)
      decoded = code.decode
      symbol = Symbol.new(
        kind: code.kind,
        version: code.version,
        error_level: code.error_level,
        mask: code.mask,
        width: code.width,
        height: code.height,
        quiet_zone: code.quiet_zone,
        payload: decoded.text,
        eci: decoded.eci,
        fnc1: decoded.fnc1,
        structured_append: decoded.structured_append
      )
      Result.new(status: :valid, symbol: symbol)
    rescue Eikomatrix::Qr::Error, ArgumentError => e
      invalid(e.message)
    end

    def invalid(message)
      Result.new(status: :invalid, error: message)
    end
  end
end
