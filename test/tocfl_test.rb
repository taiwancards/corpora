# frozen_string_literal: true

require_relative "test_helper"
require_relative "../lib/tocfl/bundle"
require_relative "../lib/tocfl/cover"

module TocflFixtures
  PAPERS = File.expand_path("../../data/tocfl_official/papers", __dir__)

  module_function

  def word(text, x0, y0, x1, y1, page: 1) = Tocfl::Word.new(page: page, box: Tocfl::Box.new(x0, y0, x1, y1), text: text)

  def row(*words) = Tocfl::Row.new(page: 1, words: words)

  def ink(width, height, dark = [])
    bytes = ("\xFF".b * (width * height))
    dark.each { |x, y| bytes.setbyte((y * width) + x, 0) }
    Tocfl::Ink.new(width, height, bytes)
  end

  def paper(name) = File.join(PAPERS, name)

  def paper?(name) = File.exist?(paper(name))
end

class TocflDirectionsTest < Minitest::Test
  include TocflFixtures

  def directions(rows) = Tocfl::Booklet.new(nil, []).send(:directions, rows)

  def test_a_translation_without_a_directions_label_keeps_its_spaces
    rows = [
      row(word("說明：在這個部分，每題有一張圖片。", 90, 150, 500, 163)),
      row(word("Petunjuk:", 90, 170, 140, 180), word("pada", 145, 170, 170, 180), word("bagian", 175, 170, 210, 180)),
      row(word("ini", 90, 190, 110, 200), word("ada", 115, 190, 135, 200))
    ]

    assert_equal("說明：在這個部分，每題有一張圖片。\nPetunjuk: pada bagian ini ada", directions(rows))
  end

  def test_translation_spacing_follows_the_printed_gaps
    rows = [
      row(word("說明：請選出圖片。", 90, 150, 300, 163)),
      row(
        word("Petunjuk", 90, 170, 130, 180),
        word(":", 132, 170, 135, 180),
        word("gambar", 140, 170, 170, 180),
        word("(A)", 172, 170, 182, 180),
        word("(B)", 182, 170, 192, 180)
      )
    ]

    assert_equal("說明：請選出圖片。\nPetunjuk : gambar (A)(B)", directions(rows))
  end

  def test_the_chinese_paragraph_loses_layout_spaces
    rows = [row(word("說明：在這個", 90, 150, 200, 163), word("部分，", 205, 150, 260, 163))]

    assert_equal("說明：在這個部分，", directions(rows))
  end

  def test_a_japanese_translation_gets_its_own_line
    rows = [
      row(word("說明：請選出圖片。", 90, 150, 300, 163)),
      row(word("説明：第一部では、絵", 90, 170, 300, 183)),
      row(word("を選んでください。", 90, 190, 300, 203))
    ]

    assert_equal(
      "說明：請選出圖片。\n説明：第一部では、絵を選んでください。",
      directions(rows)
    )
  end

  def test_labels_inside_the_chinese_text_do_not_start_the_translation
    rows = [row(word("說明：從(A)(B)(C)三張圖片中選出答案。", 90, 150, 400, 163))]

    assert_equal("說明：從(A)(B)(C)三張圖片中選出答案。", directions(rows))
  end
end

class TocflTextTest < Minitest::Test
  def test_known_font_substitutions_count_as_misencoded
    %w[帄 帅 頇 尌 詴 爮 孙 爯].each { |char| assert_match(Tocfl::Text::MISENCODED, char) }
    refute_match(Tocfl::Text::MISENCODED, "平幼須就試爸宇版")
  end

  def test_ambiguous_characters_are_listed
    assert_match(Tocfl::Text::MISENCODED_AMBIGUOUS, "付")
    assert_match(Tocfl::Text::MISENCODED_AMBIGUOUS, "仙")
  end

  def test_a_drawn_box_joins_chinese_text_without_spaces
    assert_equal("理賠。□然而，", Tocfl::Text.join(["理賠。", "□", "然而，"]))
  end

  def test_a_split_label_keeps_its_printed_brackets
    word = Tocfl::Word.new(page: 1, box: Tocfl::Box.new(0, 0, 60, 10), text: "（B）（C）")

    assert_equal(["（B）", "（C）"], Tocfl::Text.split_word(word).map(&:text))
  end
end

class TocflCoverTest < Minitest::Test
  def test_minutes_are_read_in_chinese_and_english
    assert_equal(60, Tocfl::Cover.scan("一、這份題本共 50 題，考試時間為 60 分鐘。"))
    assert_equal(50, Tocfl::Cover.scan("You have 50 minutes"))
  end

  def test_no_minutes_gives_nil
    assert_nil(Tocfl::Cover.scan("作答注意事項"))
  end

  def test_the_cover_of_band_c_set_2_reading_gives_sixty
    skip("official papers absent") unless TocflFixtures.paper?("rd_mock2_test_BandC_t.pdf")

    document = Tocfl::Document.new(TocflFixtures.paper("rd_mock2_test_BandC_t.pdf"))

    assert_equal(60, Tocfl::Cover.minutes(document))
  end
end

class TocflBundleRulesTest < Minitest::Test
  include TocflFixtures

  def bundle(**overrides)
    paper = {slug: "x-listening", band: "A", skill: "listening", paper: "none.pdf", answers: {"1" => "A"}, minutes: 50}
    Tocfl::Bundle.new(paper.merge(overrides), papers_dir: "/nowhere", media_dir: "/nowhere", out_dir: Dir.mktmpdir)
  end

  def instruction(text)
    {
      instruction: Tocfl::Booklet::Instruction.new(rows: [row(word(text, 90, 100, 500, 113))], text: text)
    }
  end

  def test_a_missing_time_limit_fails_the_build
    error = assert_raises(ArgumentError) { bundle(minutes: nil).build }

    assert_match(/no time limit/, error.message)
  end

  def test_novice_pauses_come_from_the_booklet
    pauses = bundle.send(
      :stated_pauses,
      instruction(
        "每題念兩次，第一次念完以後，先停五秒，再念第二次。第二次念完以後停十秒，就繼續下一題。"
      )
    )

    assert_equal({"pause_seconds" => 5, "pause_after_seconds" => 10}, pauses)
  end

  def test_a_single_reading_states_only_the_pause_after
    pauses = bundle.send(
      :stated_pauses,
      instruction("每題只念一遍，選項念完以後停五秒，就繼續下一題。")
    )

    assert_equal({"pause_seconds" => 5, "pause_after_seconds" => 5}, pauses)
  end

  def test_chinese_numerals
    target = bundle

    assert_equal(10, target.send(:seconds, "十"))
    assert_equal(5, target.send(:seconds, "五"))
    assert_equal(12, target.send(:seconds, "12"))
  end

  def test_emphasis_ranges_follow_the_text
    target = bundle
    target.define_singleton_method(:underlined) { |_page, _tokens, _document| [["", "不對", "underline"]] }

    assert_equal(
      [[11, 2, "underline"]],
      target.send(:emphasis, "關於這封信，下面哪一個不對？", [[1, []]])
    )
  end

  def test_emphasis_uses_the_preceding_characters_to_find_the_right_occurrence
    target = bundle
    target.define_singleton_method(:underlined) { |_page, _tokens, _document| [["地，", "他們", "bold"]] }

    assert_equal([[10, 2, "bold"]], target.send(:emphasis, "他們來了。到了此地，他們走了。", [[1, []]]))
  end

  def test_two_columns_are_read_column_by_column
    target = bundle
    rows = [
      row(
        word("1.", 85, 242, 95, 256),
        word("請使用主支架駐車。", 99, 242, 280, 256),
        word("4.", 300, 242, 310, 256),
        word("若引擎機油", 314, 242, 490, 256)
      ),
      row(word("身會導致誤判。", 99, 262, 200, 276), word("建議使用的機油", 314, 262, 490, 276)),
      row(
        word("2.", 85, 282, 95, 296),
        word("啟動引擎。", 99, 282, 250, 296),
        word("5.", 300, 282, 310, 296),
        word("檢查加油蓋。", 314, 282, 470, 296)
      ),
      row(word("分鐘後熄火。", 99, 302, 200, 316), word("否完好。", 314, 302, 400, 316))
    ]
    left, right = target.send(:columns, rows).map(&:first).reject(&:empty?)

    assert_equal(%w[1. 身會導致誤判。 2. 分鐘後熄火。], left.map { |line| line.words.first.text })
    assert_equal(%w[4. 建議使用的機油 5. 否完好。], right.map { |line| line.words.first.text })
  end

  def test_a_heading_after_a_paragraph_starts_its_own_line
    rows = [
      row(word("並嚴禁百姓私售。", 85, 100, 491, 114)),
      row(word("官、私兩分", 85, 120, 160, 134)),
      row(word("食鹽是民生必需品，", 113, 140, 491, 154)),
      row(word("自古以來。", 85, 160, 300, 174))
    ]

    assert_equal(
      "並嚴禁百姓私售。\n官、私兩分\n食鹽是民生必需品，自古以來。",
      bundle.send(:flow, rows)
    )
  end

  def test_preview_questions_start_their_own_lines
    rows = [
      row(word("請你聽完報告後，回答下面三個問題：", 85, 100, 491, 114)),
      row(word("45.", 85, 120, 100, 134), word("說話的人認為什麼？", 104, 120, 300, 134)),
      row(word("現在請聽報告。", 85, 140, 200, 154))
    ]

    assert_equal(
      "請你聽完報告後，回答下面三個問題：\n45. 說話的人認為什麼？\n現在請聽報告。",
      bundle.send(:flow, rows)
    )
  end

  def test_numbered_preview_questions_are_not_a_column
    rows = (14..17).map.with_index do |number, index|
      y = 100 + (index * 20)
      row(
        word("#{number}.", 85, y, 100, y + 14),
        word("問題#{number}什麼是對的？", 110, y, 300 + (index * 30), y + 14)
      )
    end

    assert_equal([[rows, false]], bundle.send(:columns, rows))
  end

  def test_prose_rows_stay_whole
    rows = [
      row(word("在每次騎乘機車前，應檢查引擎機油量。", 85, 138, 491, 152)),
      row(word("任何漏油跡象，請回本廠檢查。", 85, 158, 491, 172))
    ]

    assert_equal([[rows, false]], bundle.send(:columns, rows))
  end
end

class TocflFrameTest < Minitest::Test
  include TocflFixtures

  def test_growth_follows_ink_connected_to_the_content
    dark = (10..30).map { |x| [x, 20] } + (20..20).flat_map { |x| (20..40).map { |y| [x, y] } }
    frame = Tocfl::Frame.new(ink(60, 60, dark), [], [0, 0, 60, 60])

    assert_equal([10, 15, 31, 41], frame.grow([15, 15, 25, 25]))
  end

  def test_a_neighbor_on_the_edge_is_left_out_without_cutting_content
    dark = (12..18).flat_map { |x| (12..18).map { |y| [x, y] } } +
      (30..40).flat_map { |x| (5..40).map { |y| [x, y] } }
    frame = Tocfl::Frame.new(ink(60, 60, dark), [], [0, 0, 60, 60])
    rect = frame.retreat(
      frame.grow([12, 12, 19, 19]).then { |grown| [grown[0], grown[1], 32, grown[3]] },
      [12, 12, 19, 19]
    )

    assert_operator(rect[2], :<=, 30)
  end

  def test_padding_stops_before_other_ink
    dark = (10..20).map { |x| [x, 10] } + [[10, 14]]
    frame = Tocfl::Frame.new(ink(40, 40, dark), [], [0, 0, 40, 40])

    assert_equal([7, 7, 24, 14], frame.pad([10, 10, 21, 11], 3))
  end
end

class TocflAbsorbTest < Minitest::Test
  include TocflFixtures

  def test_a_faint_rule_just_under_a_picture_is_taken_in
    dark = (10..30).flat_map { |x| (10..30).map { |y| [x, y] } } + (8..32).map { |x| [x, 34] }
    frame = Tocfl::Frame.new(ink(60, 60, dark), [], [0, 0, 60, 60])
    rect = frame.retreat(frame.grow([10, 10, 31, 31]), [10, 10, 31, 31])

    assert_equal([8, 10, 33, 35], frame.absorb(rect, [], 8))
  end

  def test_a_large_neighbor_is_not_taken_in
    dark = (10..30).flat_map { |x| (10..30).map { |y| [x, y] } } +
      (5..140).flat_map { |x| (36..140).map { |y| [x, y] } }
    frame = Tocfl::Frame.new(ink(150, 150, dark), [], [0, 0, 150, 150])
    rect = frame.retreat(frame.grow([10, 10, 31, 31]), [10, 10, 31, 31])

    assert_equal([10, 10, 31, 31], frame.absorb(rect, [], 8))
  end
end

class TocflCropCheckTest < Minitest::Test
  include TocflFixtures

  def test_ink_crossing_a_border_is_reported
    dark = (5..30).map { |x| [x, 20] }

    assert_equal(["right"], Tocfl::CropCheck.edges(ink(40, 40, dark), [0, 10, 20, 20]))
  end

  def test_ink_ending_at_a_border_is_not_reported
    dark = (5..19).map { |x| [x, 20] }

    assert_empty(Tocfl::CropCheck.edges(ink(40, 40, dark), [0, 10, 20, 20]))
  end
end

class TocflScriptTest < Minitest::Test
  include TocflFixtures

  def script = Tocfl::Script.new(nil)

  def test_a_wrapped_introduction_is_one_line
    assert(
      script.send(
        :wrapped?,
        "最近南部的醫院推出一項新措施。請聽這段對話，然後回答下面三個",
        "問題："
      )
    )
    refute(script.send(:wrapped?, "說明。", "現在請聽對話。"))
    refute(script.send(:wrapped?, "(C) 美國", "22 男 美美"))
  end

  def test_numbers_keep_their_printed_form
    assert_equal("21 男　美美", script.send(:printed, "21 男 美美", "男　美美"))
    assert_equal("8.", script.send(:printed, "8.", ""))
  end

  def test_speaker_labels_keep_the_printed_separator
    assert_equal("男　美美", script.send(:speaker, "男 美美"))
    assert_equal("男：美美", script.send(:speaker, "男：美美"))
    assert_equal("女 1　妳們", script.send(:speaker, "女 1 妳們"))
  end

  def test_a_label_centred_beside_a_two_line_turn_joins_the_turn
    rows = [
      row(word("老師，我剛剛問林老師了", 102, 292, 528, 304)),
      row(word("女", 66, 302, 78, 314)),
      row(word("不練習。", 102, 310, 150, 322))
    ]
    placed = script.send(:place_labels, rows)

    assert_equal(["女 老師，我剛剛問林老師了", "不練習。"], placed.map(&:text))
  end

  def test_a_first_line_indent_starts_a_paragraph_even_after_a_full_line
    above = row(word("把握當下，而不是一味擔心未來，造成自己莫大的痛苦。", 92, 498, 510, 510))
    indented = row(word("所以，人們才會說", 116, 518, 300, 530))

    assert(script.send(:paragraph_start?, above, indented, 92, false))
  end

  def test_a_hanging_indent_inside_a_speech_is_a_wrap
    above = row(
      word(
        "女：有什麼好孤單？我們現在的生活也很好啊！想做什麼就做什麼，多自由啊！",
        90,
        100,
        510,
        112
      )
    )
    continued = row(
      word("再說，有了家庭以後，生活上所有的花費也會跟著增加。", 114, 120, 480, 132)
    )

    refute(script.send(:paragraph_start?, above, continued, 90, true))
  end

  def test_a_blank_line_starts_a_paragraph
    assert(
      script.send(
        :paragraph_start?,
        row(word("說明。", 90, 100, 300, 112)),
        row(word("請聽。", 90, 140, 200, 152)),
        90,
        true
      )
    )
  end

  def test_a_line_ending_in_a_comma_wraps_into_the_next_line
    assert(script.send(:wrapped?, "以下節錄這位教授廣播的內容，", "請聽完後回答五個問題。"))
  end

  def test_band_c_set_1_keeps_each_dialogue_with_its_questions
    skip("official papers absent") unless TocflFixtures.paper?("ls_mock_test_BandC_listen.pdf")

    parsed = Tocfl::Script.new(Tocfl::Document.new(TocflFixtures.paper("ls_mock_test_BandC_listen.pdf"))).parse
    group = parsed.for_number(5)

    assert_includes(parsed.transcript(group), "呼叫器")
    refute_includes(parsed.transcript(parsed.for_number(8)), "呼叫器")
  end
end

class TocflClipPlanTest < Minitest::Test
  Clip = Tocfl::Audio::Clip

  def clip(name, seconds) = Clip.new(path: "#{name}.mp3", name: name, seconds: seconds, sha256: name, silences: [])

  def test_a_short_announcement_before_the_part_one_instructions_is_the_opening
    clips = [
      clip("1-00-1", 6.0),
      clip("1-00-2", 100.3),
      clip("1-01", 20),
      clip("2-00", 103.8),
      clip("2-02", 20),
      clip("3-00", 3.6)
    ]
    plan = Tocfl::ClipPlan.new(clips, [[[1]], [[2]]]).build

    assert_equal(["1-00-1"], plan.opening.map(&:name))
    assert_equal(["1-00-2"], plan.intros[1].map(&:name))
    assert_equal(["3-00"], plan.closing.map(&:name))
  end
end

class TocflCorrectionsTest < Minitest::Test
  def test_every_correction_carries_its_reason
    Tocfl::Corrections::PART_TITLES.each do |entry|
      refute_empty(entry[:reason])
      refute_empty(entry[:title])
    end
  end

  def test_the_scanned_band_b_set_5_heading_is_corrected
    assert_equal("二、段落", Tocfl::Corrections.part_title("b-set5-listening", 2)[:title])
    assert_nil(Tocfl::Corrections.part_title("b-set5-listening", 1))
  end
end
