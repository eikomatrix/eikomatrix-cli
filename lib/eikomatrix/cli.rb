# frozen_string_literal: true

require "json"
require "eikomatrix/version"
require "eikomatrix/validator"

module Eikomatrix
  # The `eikomatrix` command: `eikomatrix validate FILE... [--json]`.
  #
  # `Cli.run(argv, stdout:, stderr:)` runs one command and returns its exit
  # code: 0 every file is a valid symbol, 1 a file is not a valid symbol,
  # 2 a usage error or a file that could not be read.
  module Cli
    USAGE = <<~USAGE
      eikomatrix — validate matrix symbol files (QR Code, Micro QR Code, rMQR)

      Usage:
        eikomatrix validate FILE... [--json]
        eikomatrix --version
        eikomatrix --help

      Commands:
        validate    Decode each FILE as a matrix symbol (a module-grid text file)
                    and report whether it is valid
        version     Print the version

      Options:
        --json      Emit the validate results as a JSON array
        -h, --help  Print this help
        -V, --version
                    Print the version

      Exit codes:
        0  every file is a valid matrix symbol
        1  a file is not a valid matrix symbol
        2  a usage error, or a file could not be read
    USAGE

    module_function

    def run(argv, stdout: $stdout, stderr: $stderr)
      args = argv.dup
      command = args.shift
      case command
      when nil
        stderr.puts "eikomatrix: missing command"
        stderr.write USAGE
        2
      when "-h", "--help", "help"
        stdout.write USAGE
        0
      when "-V", "--version", "version"
        stdout.puts "eikomatrix #{VERSION}"
        0
      when "validate"
        validate(args, stdout: stdout, stderr: stderr)
      else
        stderr.puts "eikomatrix: unknown command: #{command}"
        stderr.write USAGE
        2
      end
    end

    def validate(args, stdout:, stderr:)
      json = false
      files = []
      end_of_options = false
      args.each do |arg|
        unless end_of_options
          case arg
          when "--"
            end_of_options = true
            next
          when "--json"
            json = true
            next
          when "-h", "--help"
            stdout.write USAGE
            return 0
          end
          if arg.start_with?("-") && arg != "-"
            stderr.puts "eikomatrix: unknown option: #{arg}"
            return 2
          end
        end
        files << arg
      end
      if files.empty?
        stderr.puts "eikomatrix: validate requires at least one FILE"
        return 2
      end

      results = files.map { |file| [file, Validator.validate_file(file)] }

      if json
        stdout.puts render_json(results)
      else
        results.each do |path, result|
          case result.status
          when :valid, :invalid
            stdout.puts text_line(path, result)
          when :error
            stderr.puts "eikomatrix: #{path}: #{result.error}"
          end
        end
      end

      results.map { |_, result| result.exit_code }.max || 0
    end

    # One human-readable result line for a valid or invalid file.
    def text_line(path, result)
      case result.status
      when :valid
        "#{path}: valid: #{describe(result.symbol)}"
      when :invalid
        "#{path}: invalid: #{result.error}"
      end
    end

    # The one-line description of a valid symbol: family, version, error
    # level, mask, module grid and decoded payload.
    def describe(symbol)
      error_level = symbol.error_level ? "error level #{symbol.error_level}" : "no error correction"
      "#{kind_name(symbol.kind)} version #{symbol.version}, #{error_level}, " \
        "mask #{symbol.mask}, #{symbol.width}x#{symbol.height} modules, " \
        "payload #{symbol.payload.inspect}"
    end

    def kind_name(kind)
      case kind
      when :qr then "QR Code"
      when :micro_qr then "Micro QR Code"
      when :rmqr then "rMQR"
      else kind.to_s
      end
    end

    # Renders the `--json` output: a JSON array with one object per file.
    def render_json(results)
      return "[]" if results.empty?

      items = results.map { |path, result| "  #{JSON.generate(json_item(path, result))}" }
      "[\n#{items.join(",\n")}\n]"
    end

    def json_item(path, result)
      case result.status
      when :valid
        symbol = result.symbol
        {
          "path" => path,
          "status" => "valid",
          "kind" => symbol.kind.to_s,
          "version" => symbol.version,
          "error_level" => symbol.error_level,
          "mask" => symbol.mask,
          "width" => symbol.width,
          "height" => symbol.height,
          "quiet_zone" => symbol.quiet_zone,
          "payload" => symbol.payload,
          "eci" => symbol.eci,
          "fnc1" => symbol.fnc1,
          "structured_append" => structured_append_json(symbol.structured_append),
        }
      else
        { "path" => path, "status" => result.status.to_s, "error" => result.error }
      end
    end

    def structured_append_json(append)
      return nil unless append

      { "index" => append.index, "total" => append.total, "parity" => append.parity }
    end
  end
end
