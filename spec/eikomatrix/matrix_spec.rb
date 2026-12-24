# frozen_string_literal: true

require "spec_helper"

describe Eikomatrix::Matrix do
  let(:grid) { [true, false, false, false, false, true] }

  describe ".new" do
    it "builds a matrix from the module grid and quiet zone" do
      matrix = described_class.new(3, 2, grid, 2)

      expect(matrix).to be_a(described_class)
      expect(matrix.width).to eq(3)
      expect(matrix.height).to eq(2)
      expect(matrix.modules).to eq(grid)
      expect(matrix.quiet_zone).to eq(2)
    end

    it "defaults the quiet zone to 0" do
      expect(described_class.new(3, 2, grid).quiet_zone).to eq(0)
    end

    it "raises LossError carrying the report for a zero extent" do
      expect { described_class.new(0, 1, []) }.to raise_error(Eikomatrix::LossError) do |error|
        expect(error.report).to be_a(Eikomatrix::LossReport)
        expect(error.report.faithful?).to be(false)
        entry = error.report.entries.first
        expect(entry.code).to eq("empty-matrix")
        expect(entry.detail).to include("matrix extent 0x1 must be non-zero")
        expect(error.message).to eq(error.report.to_s)
      end
    end

    it "raises LossError for a zero height" do
      expect { described_class.new(2, 0, []) }
        .to raise_error(Eikomatrix::LossError, /empty-matrix/)
    end

    it "raises LossError when the module count does not match the extent" do
      expect { described_class.new(2, 2, [true, false, true], 4) }
        .to raise_error(Eikomatrix::LossError) do |error|
          entry = error.report.entries.first
          expect(entry.code).to eq("module-count")
          expect(entry.detail).to eq("matrix 2x2 expects 4 modules, got 3")
        end
    end

    it "raises LossError when the extent overflows" do
      expect { described_class.new(2**32, 2**32, []) }
        .to raise_error(Eikomatrix::LossError) do |error|
          expect(error.report.entries.first.code).to eq("dimension-overflow")
        end
    end

    it "rejects a non-boolean module" do
      expect { described_class.new(2, 1, [true, 1]) }
        .to raise_error(TypeError, /modules\[1\] must be true or false/)
    end

    it "rejects a non-Array module grid" do
      expect { described_class.new(2, 1, "..#") }
        .to raise_error(TypeError, /modules must be an Array of booleans/)
    end

    it "rejects negative extents and out-of-range quiet zones" do
      expect { described_class.new(-1, 1, []) }
        .to raise_error(ArgumentError, /width must be a non-negative Integer/)
      expect { described_class.new(1, 1, [true], 256) }
        .to raise_error(ArgumentError, /quiet_zone must be an Integer in 0\.\.255/)
      expect { described_class.new(1, 1, [true], -1) }
        .to raise_error(ArgumentError, /quiet_zone must be an Integer in 0\.\.255/)
    end
  end

  describe "grid accessors" do
    let(:matrix) { described_class.new(3, 2, grid, 2) }

    it "reads modules in row-major order" do
      expect(matrix.module(0, 0)).to be(true)
      expect(matrix.module(0, 2)).to be(false)
      expect(matrix.module(1, 2)).to be(true)
    end

    it "returns nil from #module out of bounds" do
      expect(matrix.module(2, 0)).to be_nil
      expect(matrix.module(0, 3)).to be_nil
      expect(matrix.module(-1, 0)).to be_nil
      expect(matrix.module(0, -1)).to be_nil
    end

    it "treats out-of-bounds modules as light in #dark?" do
      expect(matrix.dark?(1, 2)).to be(true)
      expect(matrix.dark?(0, 1)).to be(false)
      expect(matrix.dark?(2, 0)).to be(false)
      expect(matrix.dark?(-1, 0)).to be(false)
    end

    it "returns the rows and the flat module grid" do
      expect(matrix.rows).to eq([[true, false, false], [false, false, true]])
      expect(matrix.modules).to eq(grid)
    end

    it "renders the ASCII grid" do
      expect(matrix.to_ascii).to eq("#..\n..#\n")
    end
  end

  describe "#==" do
    it "compares extents, modules and quiet zone by value" do
      expect(described_class.new(3, 2, grid, 2))
        .to eq(described_class.new(3, 2, grid, 2))
      expect(described_class.new(3, 2, grid, 2))
        .not_to eq(described_class.new(3, 2, grid, 0))
      expect(described_class.new(3, 2, grid, 2))
        .not_to eq(described_class.new(3, 2, [true, true, true, false, false, false], 2))
      expect(described_class.new(3, 2, grid, 2)).not_to eq("not a matrix")
    end
  end

  describe "#inspect" do
    it "reports the class, extent and quiet zone" do
      expect(described_class.new(3, 2, grid, 2).inspect)
        .to eq("#<Eikomatrix::Matrix width=3 height=2 quiet_zone=2>")
    end
  end

  describe "interoperation with Eikomatrix::Qr" do
    it "reproduces a QR Code's module grid" do
      code = Eikomatrix::Qr.make("HELLO WORLD", error: "M", mask: 0)
      matrix = described_class.new(code.width, code.height, code.modules, code.quiet_zone)

      expect(matrix.rows).to eq(code.matrix)
      expect(matrix.to_ascii).to eq(code.to_ascii)
      expect(matrix.dark?(0, 0)).to eq(code.dark?(0, 0))
      expect(matrix.quiet_zone).to eq(4)
    end
  end
end
