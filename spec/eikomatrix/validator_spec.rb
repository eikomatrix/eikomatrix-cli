# frozen_string_literal: true

require "spec_helper"

describe Eikomatrix::Validator do
  describe ".validate_text" do
    it "validates a QR Code module grid" do
      text = Eikomatrix::Qr.make("HELLO WORLD", error: "M", mask: 0).to_ascii
      result = described_class.validate_text(text)

      expect(result).to be_valid
      expect(result.exit_code).to eq(0)
      symbol = result.symbol
      expect(symbol.kind).to eq(:qr)
      expect(symbol.version).to eq(1)
      expect(symbol.error_level).to eq("M")
      expect(symbol.mask).to eq(0)
      expect(symbol.width).to eq(21)
      expect(symbol.height).to eq(21)
      expect(symbol.quiet_zone).to eq(4)
      expect(symbol.payload).to eq("HELLO WORLD")
      expect(symbol.eci).to be_nil
      expect(symbol.fnc1).to be_nil
      expect(symbol.structured_append).to be_nil
    end

    it "validates Micro QR Code and rMQR module grids" do
      micro = described_class.validate_text(Eikomatrix::Qr.make_micro("12345").to_ascii)
      expect(micro).to be_valid
      expect(micro.symbol.kind).to eq(:micro_qr)
      expect(micro.symbol.payload).to eq("12345")

      rmqr = described_class.validate_text(Eikomatrix::Qr.make_rmqr("HELLO").to_ascii)
      expect(rmqr).to be_valid
      expect(rmqr.symbol.kind).to eq(:rmqr)
      expect(rmqr.symbol.payload).to eq("HELLO")
    end

    it "reports the ECI, FNC1 and Structured Append headers" do
      eci = described_class.validate_text(
        Eikomatrix::Qr.make_rmqr("hello", eci: 26).to_ascii
      )
      expect(eci.symbol.eci).to eq(26)

      fnc1 = described_class.validate_text(Eikomatrix::Qr.make("HELLO", fnc1: :first).to_ascii)
      expect(fnc1.symbol.fnc1).to eq("first")

      codes = Eikomatrix::Qr.make_structured("A" * 100, 3)
      append = described_class.validate_text(codes[0].to_ascii).symbol.structured_append
      expect(append.index).to eq(0)
      expect(append.total).to eq(3)
      expect(append.parity).to be_an(Integer)
    end

    it "reports an invalid symbol with exit code 1" do
      all_light = (["#{'.' * 21}\n"] * 21).join
      result = described_class.validate_text(all_light)

      expect(result.status).to eq(:invalid)
      expect(result.exit_code).to eq(1)
      expect(result.error).to include("format information")
    end

    it "reports a malformed grid as invalid" do
      result = described_class.validate_text("###\n#.\n")

      expect(result.exit_code).to eq(1)
      expect(result.error).to include("line 2: expected 3 modules, got 2")
    end
  end

  describe ".validate_bytes" do
    it "reports a PNG projection as invalid (not decoded yet)" do
      png = Eikomatrix::Qr.make("PNG").png
      result = described_class.validate_bytes(png)

      expect(result.exit_code).to eq(1)
      expect(result.error).to include("PNG input is not supported yet")
    end

    it "reports non-UTF-8 bytes as invalid" do
      result = described_class.validate_bytes("\xff\xfe".b)

      expect(result.exit_code).to eq(1)
      expect(result.error).to include("not a matrix symbol")
    end
  end

  describe ".validate_file" do
    it "reports an unreadable file as an error with exit code 2" do
      result = described_class.validate_file("/nonexistent/eikomatrix-cli.txt")

      expect(result.status).to eq(:error)
      expect(result.exit_code).to eq(2)
      expect(result.error).not_to be_empty
    end
  end
end
