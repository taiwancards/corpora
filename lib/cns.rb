# frozen_string_literal: true

require_relative "corpus"

module Cns
  UNICODE_FILES = %w[
    CNS2UNICODE_Unicode_BMP.txt
    CNS2UNICODE_Unicode_2.txt
    CNS2UNICODE_Unicode_3.txt
    CNS2UNICODE_Unicode_15.txt
  ]
    .freeze
  CODE_POINT = /\A[0-9A-F]{4,6}\z/

  module_function

  def rows(name)
    path = Corpus.corpora("cns11643", name)
    return {} unless path.exist?

    path.each_line.with_object({}) do |line, memo|
      code, *rest = line.split("\t").map(&:strip)
      memo[code] = rest unless code.nil? || rest.empty?
    end
  end

  def characters
    UNICODE_FILES.each_with_object({}) do |name, memo|
      rows(name).each do |code, values|
        point = values.first.to_s
        memo[code] ||= [point.to_i(16)].pack("U") if point.match?(CODE_POINT)
      end
    end
  end
end
