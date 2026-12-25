# frozen_string_literal: true

require "twfilter"

require_relative "corpus"

module OriginFilter
  POLICY = TWFilter::Policy.new(han_range: (1..Float::INFINITY), min_han_ratio: 0.0, max_tier: :rare)
  CHECKS = [TWFilter::Checks::Script, TWFilter::Checks::Lexicon, TWFilter::Checks::Erhua, TWFilter::Checks::Wenyan].freeze

  Verdict = Data.define(:ok, :reasons)

  module_function

  def inspect_text(text)
    subject = TWFilter::Subject.new(text, policy: POLICY)
    findings = CHECKS.flat_map { |check| check.call(subject) }

    Verdict.new(
      ok: findings.none?(&:reject?),
      reasons: findings.select(&:reject?).map { |finding| [finding.code, finding.detail].compact.join(": ") }
    )
  end

  def keep?(text) = inspect_text(text).ok
end
