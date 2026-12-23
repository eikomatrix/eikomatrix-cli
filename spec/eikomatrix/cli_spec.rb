# frozen_string_literal: true

require "spec_helper"
require "json"
require "stringio"
require "tmpdir"

describe Eikomatrix::Cli do
  let(:stdout) { StringIO.new }
  let(:stderr) { StringIO.new }

  around do |example|
    Dir.mktmpdir("eikomatrix-cli") do |dir|
      @dir = dir
      example.run
    end
  end

  def run(*argv)
    described_class.run(argv, stdout: stdout, stderr: stderr)
  end

  def write(name, content)
    File.join(@dir, name).tap { |path| File.write(path, content) }
  end

  let(:qr_ascii) { Eikomatrix::Qr.make("HELLO WORLD", error: "M", mask: 0).to_ascii }
  let(:invalid_grid) { (["#{'.' * 21}\n"] * 21).join }

  describe "--version" do
    it "prints the version and exits 0" do
      expect(run("--version")).to eq(0)
      expect(stdout.string).to eq("eikomatrix #{Eikomatrix::VERSION}\n")
      expect(stderr.string).to eq("")
    end
  end

  describe "--help" do
    it "prints the usage and exits 0" do
      expect(run("--help")).to eq(0)
      expect(stdout.string).to include("eikomatrix validate FILE...")
    end
  end

  describe "validate" do
    it "validates a module-grid text file and exits 0" do
      path = write("hello.txt", qr_ascii)
      expect(run("validate", path)).to eq(0)
      expect(stdout.string)
        .to eq("#{path}: valid: QR Code version 1, error level M, mask 0, " \
               "21x21 modules, payload \"HELLO WORLD\"\n")
      expect(stderr.string).to eq("")
    end

    it "reports an invalid symbol and exits 1" do
      path = write("bad.txt", invalid_grid)
      expect(run("validate", path)).to eq(1)
      expect(stdout.string).to start_with("#{path}: invalid: ")
      expect(stdout.string).to include("format information")
    end

    it "reports an unreadable file on stderr and exits 2" do
      path = File.join(@dir, "missing.txt")
      expect(run("validate", path)).to eq(2)
      expect(stdout.string).to eq("")
      expect(stderr.string).to include(path)
    end

    it "exits 2 for usage errors" do
      expect(run).to eq(2)
      expect(run("validate")).to eq(2)
      expect(run("validate", "--bogus", "x")).to eq(2)
      expect(run("bogus")).to eq(2)
      expect(run("validate", "--json")).to eq(2)
    end

    it "exits 0 when every file is valid" do
      first = write("first.txt", qr_ascii)
      second = write("second.txt", Eikomatrix::Qr.make_micro("42").to_ascii)
      expect(run("validate", first, second)).to eq(0)
      expect(stdout.string.lines.size).to eq(2)
    end

    it "emits a JSON array with one object per file" do
      good = write("good.txt", qr_ascii)
      bad = write("bad.txt", invalid_grid)
      missing = File.join(@dir, "missing.txt")
      expect(run("validate", "--json", good, bad, missing)).to eq(2)

      payload = JSON.parse(stdout.string)
      expect(payload).to be_an(Array)
      expect(payload.size).to eq(3)

      valid_item = payload[0]
      expect(valid_item.keys).to eq(%w[
        path status kind version error_level mask width height quiet_zone
        payload eci fnc1 structured_append
      ])
      expect(valid_item["path"]).to eq(good)
      expect(valid_item["status"]).to eq("valid")
      expect(valid_item["kind"]).to eq("qr")
      expect(valid_item["version"]).to eq(1)
      expect(valid_item["error_level"]).to eq("M")
      expect(valid_item["mask"]).to eq(0)
      expect(valid_item["width"]).to eq(21)
      expect(valid_item["height"]).to eq(21)
      expect(valid_item["quiet_zone"]).to eq(4)
      expect(valid_item["payload"]).to eq("HELLO WORLD")
      expect(valid_item["eci"]).to be_nil
      expect(valid_item["fnc1"]).to be_nil
      expect(valid_item["structured_append"]).to be_nil

      expect(payload[1]["path"]).to eq(bad)
      expect(payload[1]["status"]).to eq("invalid")
      expect(payload[1]["error"]).to include("format information")

      expect(payload[2]["path"]).to eq(missing)
      expect(payload[2]["status"]).to eq("error")
      expect(payload[2]["error"]).not_to be_empty
    end

    it "exits 1 when a JSON result has an invalid symbol" do
      good = write("good.txt", qr_ascii)
      bad = write("bad.txt", invalid_grid)
      expect(run("validate", "--json", good, bad)).to eq(1)
    end

    it "accepts flags after the files and after --" do
      path = write("hello.txt", qr_ascii)
      expect(run("validate", path, "--json")).to eq(0)
      expect(JSON.parse(stdout.string).first["status"]).to eq("valid")

      stdout.truncate(0)
      stdout.rewind
      expect(run("validate", "--", path)).to eq(0)
      expect(stdout.string).to include(": valid: ")
    end
  end
end
