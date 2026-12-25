# frozen_string_literal: true

require "set"

require_relative "document"
require_relative "rows"
require_relative "text"

module Tocfl
  class Script
    PART = /\A第\s*[一二三四五六七八九十]+\s*部\s*分|\A[一二三四五六七八九十]\s*、/
    TITLE = /聽力文本|腳本|Script|模擬試題|聽力測驗/i
    INTRO = /\A(以下是|下面是|下面|請聽|接下來|現在請聽|請你)/
    NUMBER = /\A(\d{1,3})\s*[.．、]\s*(.*)\z/
    BARE_NUMBER = /\A(\d{1,3})\s+(\S.*)\z/
    SPEAKER = /\A[（(]?\s*([男女]\d?|[A-Z]|Q)\s*[)）]?\s*[：:]?\s*(.*)\z/
    SPEAKER_SPACED = /\A[（(]?\s*([男女](?:\s?\d)?|Q|提問|問)\s*[)）]?\s*[：:]\s*|\A[（(]?\s*([男女](?:\s?\d(?=\s))?|Q|提問|問)\s*[)）]?\s+(?=\S)/

    Group = Data.define(:part, :numbers, :lines, :ocr)
    PARAGRAPH = 1.8
    SHORT = 40
    INDENT = 10

    attr_reader :groups, :parts

    def initialize(document)
      @document = document
    end

    def parse
      @groups = []
      @parts = 0
      units = []
      seen = []
      started = false
      lines.each do |line, ocr|
        if line.match?(PART)
          @parts += 1
          headings[@parts] = line.split(/\s+/).join("　")
          units << [:part]
          started = true
          next
        end

        next if line.match?(TITLE) && !started

        started = true
        match = line.match(NUMBER) || line.match(BARE_NUMBER)
        if match && !line.match(NUMBER) && !(seen.empty? ? match[1].to_i == 1 : match[1].to_i == seen.max + 1)
          match = nil
        end

        if match && match[1].to_i.positive? && !seen.include?(match[1].to_i)
          number = match[1].to_i
          rest = speaker(match[2].to_s.strip)
          seen << number
          entry = {number: number, text: printed(line, rest), bare: rest.empty?, ocr: ocr}
          last = units.last
          if last &&
              last.first == :cluster &&
              last[1].last[:number] == number -
              1 &&
              !last[1].last[:bare] &&
              !entry[:bare]
            last[1] << entry
          else
            units << [:cluster, [entry]]
          end
        elsif match && seen.include?(match[1].to_i)
          units << [:line, printed(line, speaker(match[2].to_s.strip)), ocr]
        elsif units.last&.first == :cluster &&
            !units.last[1].last[:bare] &&
            !units.last[1].last[:text].match?(/[。！？?」』：…]\z/) &&
            !speaker_line?(line) &&
            !intro_line?(line) &&
            !line.match?(/\A\([A-F]\)/)
          units.last[1].last[:text] = "#{units.last[1].last[:text]}#{line}"
        else
          units << [:line, line, ocr]
        end
      end

      assemble(units)
      self
    end

    def printed(line, rest)
      number = line[/\A\d{1,3}\s*[.．、]?/].delete(" ")
      rest.empty? ? number : "#{number} #{rest}"
    end

    def intro_line?(line) = !speaker_line?(line) && (line.match?(INTRO) || line.match?(/請聽|回答.{0,8}問題/))

    def speaker_line?(line) = line.match?(/\A([男女]\s?\d?|Q|提問|問)[：　]/)

    def assemble(units)
      previous = nil
      pending = []
      part = 0
      flush = lambda do
        previous[:lines].concat(pending) if previous && previous[:preview]
        pending = []
      end

      units.each do |kind, payload, ocr|
        case kind
        when :part
          flush.call
          previous = nil
          part += 1
        when :line
          pending << [payload, ocr]
        when :cluster
          if previous && previous[:preview]
            texts = pending.map(&:first)
            boundary = texts.index { |text| intro_line?(text) && !text.match?(/\A現在請聽/) }
            if boundary
              boundary -= 1 while boundary.positive? &&
                !speaker_line?(texts[boundary - 1]) &&
                !texts[boundary - 1].match?(NUMBER) &&
                !texts[boundary - 1].match?(/[。！？」』：…]\z/)
              boundary -= 1 while boundary > 1 &&
                narrative?(texts[boundary - 1]) &&
                (speaker_line?(texts[boundary - 2]) || texts[boundary - 2].match?(NUMBER))
              previous[:lines].concat(pending[0...boundary])
              pending = pending[boundary..]
            else
              previous[:lines].concat(pending)
              pending = []
            end
          end

          lead = pending
          pending = []
          texts = lead.map(&:first)
          introduced = texts.any? { |text| intro_line?(text) }
          entries = payload
          slices = entries.size > 1 && !introduced ? entries.map { |entry| [entry] } : [entries]
          slices.each_with_index do |slice, index|
            group = {
              part: [part, 1].max,
              numbers: slice.map { |entry| entry[:number] },
              lines: (index.zero? ? lead : []) +
                slice.filter_map { |entry| entry[:text] && [entry[:text], entry[:ocr]] },
              preview: index.zero? ? texts.none? { |text| !intro_line?(text) } : true
            }
            @groups << group
            previous = group
          end
        end
      end

      flush.call
      first = {}
      @groups.each { |group| first[group[:part]] ||= group }
      @groups = @groups.map do |group|
        heading = first[group[:part]].equal?(group) ? headings[group[:part]] : nil
        Group.new(
          part: group[:part],
          numbers: group[:numbers],
          lines: tidy([heading, *group[:lines].map(&:first)].compact),
          ocr: group[:lines].any?(&:last)
        )
      end
    end

    def narrative?(text)
      !speaker_line?(text) && !text.match?(NUMBER) && !text.match?(/\A\([A-F]\)/) && !intro_line?(text)
    end

    def headings = (@headings ||= {})

    def starts = (@starts ||= Set.new.compare_by_identity)

    def ended = (@ended ||= Set.new.compare_by_identity)

    def for_number(number) = groups.find { |group| group.numbers.include?(number) }

    def transcript(group) = group.lines.join("\n")

    def options(number)
      group = for_number(number)
      return {} unless group

      group.lines.filter_map { |line| line.match(/\A\(([A-F])\)\s*(.+)\z/) }.to_h { |match| [match[1], match[2]] }
    end

    private

    def lines
      raw = (1..@document.page_count).flat_map do |page|
        rows = Rows.build(Rows.tokens(@document.words(page)).reject { |token| token.text.strip.empty? })
        ocr = @document.ocr_page?(page)
        rows = rows.reject { |row| Rows.page_number?(row, @document.page_box(page)) }
        placed = place_labels(rows)
        widest = placed.map(&:x1).max
        left = placed.map(&:x0).min
        in_turn = false
        placed.each_with_index.map do |row, index|
          text = row_text(row)
          above = index.positive? ? placed[index - 1] : nil
          labelled = labelled?(text)
          if above && !labelled && paragraph_start?(above, row, left, in_turn)
            starts << text
            in_turn = false
          end

          in_turn = true if labelled
          ended << text if row.x1 < widest - SHORT
          [text, ocr]
        end
      end

      unwrap(raw)
    end

    def paragraph_start?(above, row, left, in_turn)
      return true if row.y0 - above.y1 > PARAGRAPH * [above.height, row.height].max

      row.x0 > left + INDENT && !in_turn
    end

    def labelled?(text) = speaker_line?(text) || text.match?(NUMBER) || text.match?(/\A\d{1,3}\s+[男女提問Q]/)

    def place_labels(rows)
      rows.each_with_index.each_with_object([]) do |(row, index), out|
        upper = out.last
        lower = rows[index + 1]
        lone = row.compact_text.match?(/\A[男女]\d?\z/)
        if lone && upper && lower && upper.x0 > row.x1 && lower.x0 > row.x1 && upper.y1 > row.y0 && lower.y0 < row.y1
          out[-1] = Row.new(page: upper.page, words: row.words + upper.words)
        else
          out << row
        end
      end
    end

    def unwrap(lines)
      lines.each_with_object([]) do |(line, ocr), out|
        previous = out.last
        if previous && !starts.include?(line) && !ended.include?(previous.first) && wrapped?(previous.first, line)
          joined = Text.join([previous.first, line])
          starts << joined if starts.include?(previous.first)
          ended << joined if ended.include?(line)
          out[-1] = [joined, previous.last || ocr]
        else
          out << [line, ocr]
        end
      end
    end

    def wrapped?(previous, line)
      return true if previous.match?(/[，、]\z/) && !speaker_line?(line) && !line.match?(NUMBER) && !line.match?(PART)

      if previous.match?(/[。！？?!」』：:；…）)]\z/) || previous.match?(PART) || previous.match?(TITLE)
        return false
      end

      return false if previous.match?(/\A\d{1,3}\s*[.．、]?\z/) || previous.match?(/\A\([A-F]\)/)
      return false if line.match?(PART) || line.match?(NUMBER) || line.match?(/\A\([A-F]\)/)
      return false if speaker_line?(line) || line.match?(INTRO) || line.match?(/\A[ⅠⅡⅢⅣ]/)

      true
    end

    def row_text(row)
      tokens = row.words.map(&:text)
      text = tokens.join(" ")
      Text.normalize(speaker(text))
    end

    def speaker(text)
      text.sub(SPEAKER_SPACED) do
        label = Regexp.last_match(1) || Regexp.last_match(2)
        Regexp.last_match(0).match?(/[：:]/) ? "#{label}：" : "#{label}　"
      end
    end

    def tidy(raw)
      last = nil
      raw
        .each_with_object([]) do |line, out|
          if out.any? && !starts.include?(line) && !ended.include?(last) && continuation?(line, out.last)
            out[-1] = Text.join([out[-1], line.strip])
          else
            out << line.strip
          end

          last = line
        end
        .map { |line|
          line
            .gsub(/(?<=\p{Han}|[，。！？、：；」「])\s+(?=\p{Han}|[，。！？、：；」「])/, "")
            .gsub(/(?<=#{Text::WIDE_PUNCTUATION.source})[ \t]+/o, "")
            .gsub(/[ \t]+(?=[、。，！？：；》」』）])/, "")
        }
    end

    def continuation?(line, previous)
      if line.match?(
          /\A(\d{1,3}\s*[.．]|[ⅠⅡⅢⅣⅤ]|\([A-F]\)|[（(]?[男女]\s?\d?[)）]?[：　]|Q[：　]|提問[：　]|問[：　]|[A-Z]：)/
        )
        return false
      end

      return false if line.match?(INTRO) || previous.match?(INTRO) || previous.match?(PART)

      !previous.match?(/\A\([A-F]\)/)
    end
  end
end
