# frozen_string_literal: true

require "spec_helper"

# The context architecture: GLOBAL READ-ONLY content is built once, deep-frozen
# and shared with every Ractor; CONTEXT state is per Ractor and never shared.
# A `Ractor.new` block cannot reference the enclosing example, so the module is
# spelled out inside every block.
describe "Eikomatrix Ractor safety" do
  # The validator rebuilds a symbol through the eikomatrix-qr extension, so its
  # worker-Ractor coverage depends on that extension declaring itself
  # Ractor-safe too (eikomatrix/eikomatrix-qr-ruby#20). A published
  # eikomatrix-qr that predates the marker still raises Ractor::UnsafeError,
  # and the probe below reports that as Ruby's own "terminated with exception"
  # line for the worker it spawned.
  def qr_extension_ractor_safe?
    port = Ractor.new { Eikomatrix::Qr.make("HELLO").width }
    ractor_result(port) == 21
  rescue Ractor::RemoteError
    false
  end

  describe "GLOBAL READ-ONLY (one shareable object for every Ractor)" do
    it "shares the validator tables" do
      constants = Eikomatrix::Validator.constants(false)

      expect(constants).to all(
        satisfy { |name| Ractor.shareable?(Eikomatrix::Validator.const_get(name)) }
      )
    end

    it "reads the PNG signature from a worker Ractor" do
      signature = ractor_result(Ractor.new { Eikomatrix::Validator::PNG_SIGNATURE })

      expect(signature).to eq("\x89PNG\r\n\x1A\n".b)
    end
  end

  describe "the model in a worker Ractor" do
    it "builds and reads a matrix" do
      matrix = ractor_result(Ractor.new do
        built = Eikomatrix::Matrix.new(3, 2, [true, false, false, false, false, true], 2)
        [built.width, built.height, built.quiet_zone, built.module(1, 2),
         built.dark?(2, 0), built.rows, built.to_ascii]
      end)

      expect(matrix).to eq([3, 2, 2, true, false,
                            [[true, false, false], [false, false, true]], "#..\n..#\n"])
    end

    it "compares two matrices built in the worker" do
      equal = ractor_result(Ractor.new do
        modules = [true, false, false, false, false, true]
        Eikomatrix::Matrix.new(3, 2, modules, 2) == Eikomatrix::Matrix.new(3, 2, modules, 2)
      end)

      expect(equal).to be(true)
    end

    it "reads a projection loss report" do
      report = ractor_result(Ractor.new do
        built = Eikomatrix::LossReport.loss("quiet_zone", "zone too narrow")
        [built.faithful?, built.entries.map(&:code), built.to_s]
      end)

      expect(report).to eq([false, ["quiet_zone"], "quiet_zone: zone too narrow"])
    end

    it "raises the loss error with its report" do
      error = ractor_result(Ractor.new do
        Eikomatrix::Matrix.new(3, 2, [true], 2)
        nil
      rescue Eikomatrix::LossError => e
        [e.class.name, e.report.faithful?]
      end)

      expect(error).to eq(["Eikomatrix::LossError", false])
    end
  end

  describe "the validator in a worker Ractor" do
    it "rejects a PNG projection without touching the symbol decoder" do
      result = ractor_result(Ractor.new do
        outcome = Eikomatrix::Validator.validate_bytes("\x89PNG\r\n\x1A\n".b)
        [outcome.status, outcome.exit_code, outcome.error]
      end)

      expect(result).to eq([:invalid, 1, "PNG input is not supported yet: pass a module-grid text file"])
    end

    it "rejects bytes that are not a module-grid text file" do
      result = ractor_result(Ractor.new do
        outcome = Eikomatrix::Validator.validate_bytes("\xFF\xFE".b)
        [outcome.status, outcome.error]
      end)

      expect(result).to eq([:invalid, "not a matrix symbol: expected a module-grid text file"])
    end

    it "validates a module grid" do
      skip "the bundled eikomatrix-qr extension is not Ractor-safe yet " \
           "(eikomatrix/eikomatrix-qr-ruby#20)" unless qr_extension_ractor_safe?

      grid = Eikomatrix::Qr.make("HELLO WORLD", error: "M", mask: 0).to_ascii
      result = ractor_result(Ractor.new(grid) do |text|
        outcome = Eikomatrix::Validator.validate_text(text)
        [outcome.status, outcome.exit_code, outcome.symbol.payload, outcome.symbol.kind]
      end)

      expect(result).to eq([:valid, 0, "HELLO WORLD", :qr])
    end
  end
end
