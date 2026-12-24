# frozen_string_literal: true

module Eikomatrix
  # Raised when the matrix cannot be built from the given grid: carries the
  # Eikomatrix::LossReport describing every loss.
  class LossError < StandardError
    attr_reader :report

    def initialize(message = nil, report = nil)
      @report = report
      super(message || report&.to_s)
    end
  end
end
