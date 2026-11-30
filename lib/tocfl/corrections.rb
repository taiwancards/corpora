# frozen_string_literal: true

module Tocfl
  module Corrections
    PART_TITLES = [
      {
        slug: "b-set5-listening",
        part: 2,
        title: "二、段落",
        reason: "ls_mock5_test_BandB_t.pdf page 11 is a scan without a text layer; text recognition does not read the heading 二、段落 printed in the grey band above the part 2 instructions"
      }
    ].freeze

    module_function

    def part_title(slug, part) = PART_TITLES.find { |entry| entry[:slug] == slug && entry[:part] == part }
  end
end
