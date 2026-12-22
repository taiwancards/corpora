# frozen_string_literal: true

require_relative "test_helper"
require_relative "../lib/given_names"

class GivenNamesTest < Minitest::Test
  def names = GivenNames.new(surnames: Set["周", "郭", "林", "歐陽"], simplified: Set["伦", "张"])

  def person(label, born: 1979, sex: "male") = names.person(labels: {"zh-tw" => label}, born:, sex:)

  def test_a_name_keeps_the_form_its_bearer_uses
    assert_equal("杰倫", person("周杰倫").given)
    assert_equal("台銘", person("郭台銘").given)
    assert_equal("郁婷", person("林郁婷").given)
  end

  def test_the_taiwanese_label_wins_and_a_simplified_one_is_never_converted
    assert_equal("周杰倫", names.label("zh" => "周杰伦", "zh-tw" => "周杰倫"))
    assert_nil(names.label("zh" => "周杰伦"))
  end

  def test_two_character_surnames_are_split_off
    assert_equal(%w[歐陽 娜娜], names.split("歐陽娜娜"))
    assert_nil(names.split("張三豐"))
  end

  def test_counts_positions_sexes_and_generations
    people = [person("周杰倫"), person("林倫杰", born: 1950, sex: "female")]
    row = names.characters(people).fetch("杰")

    assert_equal([1, 1, 2, 1, 1], row.values_at("first", "second", "count", "male", "female"))
    assert_nil(row["lean"])
    assert_equal(1000.0, row["cohorts"]["elder"])
  end

  def test_a_pair_is_scored_against_chance
    people = Array.new(3) { person("林郁婷") } + [person("周杰倫")]

    assert_equal([{"text" => "郁婷", "count" => 3, "pmi" => 0.415}], names.pairs(people))
  end

  def test_contours_skip_names_with_an_unknown_tone
    people = [person("林郁婷"), person("周杰倫")]

    assert_equal(
      [{"text" => "2-4-2", "count" => 1}],
      names.contours(people, {"林" => 2, "周" => 1}, {"郁" => 4, "婷" => 2})
    )
  end
end
