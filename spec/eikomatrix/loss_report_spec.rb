# frozen_string_literal: true

require "spec_helper"

describe Eikomatrix::LossReport do
  describe ".faithful" do
    it "is the empty, faithful report" do
      report = described_class.faithful

      expect(report).to be_a(described_class)
      expect(report.faithful?).to be(true)
      expect(report.entries).to eq([])
      expect(report.to_s).to eq("faithful projection")
      expect(report.inspect).to eq("#<Eikomatrix::LossReport faithful>")
    end
  end

  describe ".loss" do
    it "builds a one-entry report" do
      report = described_class.loss("module-count", "matrix 2x2 expects 4 modules, got 3")

      expect(report.faithful?).to be(false)
      expect(report.entries.length).to eq(1)
      entry = report.entries.first
      expect(entry).to be_a(Eikomatrix::LossEntry)
      expect(entry.code).to eq("module-count")
      expect(entry.detail).to eq("matrix 2x2 expects 4 modules, got 3")
      expect(report.to_s).to eq("module-count: matrix 2x2 expects 4 modules, got 3")
    end

    it "accepts Symbols for the code and detail" do
      report = described_class.loss(:mask, :unresolved)

      expect(report.entries.first.code).to eq("mask")
      expect(report.entries.first.detail).to eq("unresolved")
    end
  end

  describe "#push" do
    it "records one loss at the end of the report" do
      report = described_class.loss("unsupported-symbol", "symbology dropped")

      expect(report.push("quiet-zone", "quiet zone approximated")).to be_nil
      expect(report.entries.map(&:code)).to eq(%w[unsupported-symbol quiet-zone])
    end
  end

  describe "#merge" do
    it "appends another report's losses in order" do
      report = described_class.loss("unsupported-symbol", "symbology dropped")
      report.push("quiet-zone", "quiet zone approximated")
      other = described_class.faithful
      other.push("mask", "mask unresolved")

      report.merge(other)

      expect(report.entries.map(&:code)).to eq(%w[unsupported-symbol quiet-zone mask])
      expect(report.entries.last.detail).to eq("mask unresolved")
      expect(report.to_s)
        .to eq("unsupported-symbol: symbology dropped; " \
               "quiet-zone: quiet zone approximated; mask: mask unresolved")
    end
  end

  describe "#==" do
    it "compares the entries by value" do
      expect(described_class.loss("a", "b")).to eq(described_class.loss("a", "b"))
      expect(described_class.loss("a", "b")).not_to eq(described_class.loss("a", "c"))
      expect(described_class.faithful).not_to eq("faithful projection")
    end
  end

  describe "#inspect" do
    it "summarises the entries" do
      expect(described_class.loss("a", "b").inspect)
        .to eq("#<Eikomatrix::LossReport [a: b]>")
    end
  end
end

describe Eikomatrix::LossEntry do
  let(:entry) { Eikomatrix::LossReport.loss("code", "detail").entries.first }

  it "exposes the code and detail" do
    expect(entry.code).to eq("code")
    expect(entry.detail).to eq("detail")
  end

  it "compares entries by value" do
    expect(entry).to eq(Eikomatrix::LossReport.loss("code", "detail").entries.first)
    expect(entry).not_to eq(Eikomatrix::LossReport.loss("code", "other").entries.first)
    expect(entry).not_to eq(nil)
  end

  it "inspects its code and detail" do
    expect(entry.inspect).to eq('#<Eikomatrix::LossEntry code="code" detail="detail">')
  end
end
