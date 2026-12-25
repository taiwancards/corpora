# frozen_string_literal: true

require_relative "test_helper"
require_relative "../lib/origin_filter"

class OriginFilterTest < Minitest::Test
  def test_keeps_ordinary_taiwanese_mandarin
    assert(OriginFilter.keep?("今天天氣很好，我們去公園散步。"))
  end

  def test_rejects_china_vocabulary
    verdict = OriginFilter.inspect_text("請把這個信息轉發給所有的同事。")

    refute(verdict.ok)
    assert(verdict.reasons.any? { |reason| reason.start_with?("mainland") })
  end

  def test_rejects_cantonese_particles
    verdict = OriginFilter.inspect_text("你食咗飯未呀，我哋而家去邊度？")

    refute(verdict.ok)
    assert(verdict.reasons.any? { |reason| reason.start_with?("cantonese") })
  end

  def test_an_accepted_sentence_carries_no_reasons
    verdict = OriginFilter.inspect_text("今天天氣很好。")

    assert(verdict.ok)
    assert_empty(verdict.reasons)
  end
end
