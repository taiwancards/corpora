#!/usr/bin/env ruby
# frozen_string_literal: true

require "roo"

require_relative "lib/corpus"

MAX_DEFINITIONS = 4
MAX_LENGTH = 6
MAX_EXAMPLES = 2
HAN = /\A\p{Han}+\z/
POS = /\A\[(\p{Han}(?:、\p{Han})*)\]\z/
NUMBER = /\A[[:digit:]]+\.[[:space:]]*/
EXAMPLE = /\A如：/
CITATION = /\A[^「」]{0,60}[》〉〕][^「」]{0,40}：「/
ORIGIN = /\A(?:語本|語出|典出)/
BLANK = /\A[[:punct:][:space:]。、，]*\z/
OPENING = "「『（《〈"
CLOSING = "」』）》〉"
TERMINAL = "。！？…"
COLUMNS = {
  title: "字詞名",
  order: "多音排序",
  zhuyin: "注音一式",
  gloss: "釋義"
}.freeze

def segments(text)
  depth = 0
  previous = nil
  pieces = text.each_char.slice_after do |char|
    depth += 1 if OPENING.include?(char)
    depth -= 1 if depth.positive? && CLOSING.include?(char)
    ended = depth.zero? && (char == "。" || (char == "」" && TERMINAL.include?(previous.to_s)))
    previous = char
    ended
  end

  pieces.map { |chars| Corpus.strip(chars.join) }.reject { |piece| piece.match?(BLANK) }
end

def sense(line, pos, reading)
  definition, examples = [], []
  quoted = false

  segments(line).each do |segment|
    if segment.match?(EXAMPLE)
      quoted = true
      examples << segment
    elsif quoted && segment.start_with?("、")
      examples.last&.concat(segment)
    elsif definition.empty? && segment.match?(ORIGIN)
      definition << segment
    elsif segment.match?(CITATION) || (quoted && segment.include?("：「"))
      quoted = true
    else
      definition << segment
    end
  end

  gloss = definition.join
  return if gloss.empty?

  {"gloss" => gloss, "pos" => pos, "reading" => reading.presence, "examples" => examples.first(MAX_EXAMPLES)}.compact
end

def senses(gloss, reading)
  pos = nil
  gloss.gsub(/_x000D_|\u{FEFF}/, "").tr("\r", "\n").split("\n").filter_map do |raw|
    line = Corpus.strip(raw)
    next if line.empty?

    if line.match?(POS)
      pos = line[POS, 1]
      next
    end

    sense(line.sub(NUMBER, ""), pos, reading)
  end
end

source = Corpus.corpora("moedict/dict_revised.xlsx")
abort("missing #{source}") unless source.exist?

sheet = Roo::Excelx.new(source.to_s)
sheet.default_sheet = sheet.sheets.first
index = COLUMNS.transform_values { |name| sheet.row(1).index(name) or abort("no column #{name}") }
rows = Hash.new { |memo, title| memo[title] = [] }

sheet.each_row_streaming(offset: 1, pad_cells: true) do |cells|
  title, order, zhuyin, gloss = index.values.map { |position| Corpus.strip(cells[position]&.value) }
  next if title.length > MAX_LENGTH || !title.match?(HAN)

  rows[title] << [order.to_i, senses(gloss, zhuyin)]
end

entries = rows.filter_map do |title, readings|
  listed = readings.sort_by.with_index { |(order, _senses), position| [order, position] }.flat_map(&:last)
  [title, listed.first(MAX_DEFINITIONS)] if listed.any?
end

target = Corpus.data("huayu/moe_revised.jsonl")
target.dirname.mkpath
target.open("w") do |file|
  entries.sort_by(&:first).each { |title, listed| file.puts(JSON.generate({"t" => title, "s" => listed})) }
end

Corpus.report("moe revised", kept: entries.size, path: target.basename, bytes: target.size)
