# frozen_string_literal: true

require "json"

ROOT = File.expand_path("..", __dir__)
PATH = File.join(ROOT, "data/huayu/course_lessons.json")

data = JSON.parse(File.read(PATH))
lessons = data.fetch("lessons", []).sort_by { |lesson| lesson["number"] }
stages = data.fetch("stages", []).sort_by { |stage| stage["order"].to_i }
grammar = JSON.parse(File.read(File.join(ROOT, "data/huayu/grammar_lessons.json"))).to_h { |row| [row["slug"], row] }

pairs = lessons.flat_map { |lesson| Array(lesson["vocabulary"]).map { |word| word.values_at("zh", "pos") } }
entries = Huayu::CourseLessons.lexemes_for(pairs)

unread = []
unlinked = []
unknown_grammar = []

lessons.each do |lesson|
  Array(lesson["vocabulary"]).each do |word|
    lexeme = entries[[word["zh"], Huayu::CourseLessons.measure?(word["pos"])]]
    if word["zhuyin"].blank? && lexeme && lexeme.readings["zhuyin"].present?
      word["zhuyin"], word["pinyin"] = lexeme.readings.values_at("zhuyin", "pinyin")
    end

    unread << "#{lesson["slug"]}: #{word["zh"]}" if word["zhuyin"].blank?
    unlinked << "#{lesson["slug"]}: #{word["zh"]}" if lexeme.nil?
  end

  slugs = Array(lesson["grammar"]).map { |ref| ref["slug"] } +
    Huayu::CourseBlocks.all_parts(lesson["text"]).flat_map { |line| Array(line["grammar"]) } +
    Array(lesson["tasks"]).filter_map { |task| task["grammar"].presence }
  slugs.uniq.each { |slug| unknown_grammar << "#{lesson["slug"]}: #{slug}" unless grammar.key?(slug) }
end

analyzer = Huayu::TextAnalyzer.new(locale: :en)
builder = Huayu::CourseTasks.new(lessons, segment: -> (text) { analyzer.segment(text) })

lessons.each { |lesson| lesson["exercises"] = builder.exercises(lesson, Random.new(lesson["number"] * 7919 + 13)) }

stages.each do |stage|
  own = lessons.select { |lesson| lesson["stage"] == stage["slug"] }
  stage["exam"] = own.empty? ? [] : builder.exam(stage, own)
end

missing = builder.missing_extras.uniq
unless missing.empty?
  abort(
    "order sentences with no authored extras in data/huayu/course_order_extras.json:\n" +
      missing.map { |sentence| "  #{sentence}" }.join("\n")
  )
end

File.write(PATH, JSON.pretty_generate(data.merge("stages" => stages, "lessons" => lessons)))

short = lessons.select { |lesson| lesson["exercises"].size < Huayu::CourseTasks::TARGET }

def listed(title, rows)
  puts("#{title}: #{rows.size}")
  rows.each { |row| puts("  #{row}") }
end

puts(
  "lessons #{lessons.size}, tasks #{lessons.sum { |lesson| lesson["exercises"].size }}, exams #{stages.sum { |stage| stage["exam"].size }}"
)
listed("words without a reading", unread)
listed("grammar slugs that do not exist", unknown_grammar.uniq)
listed(
  "lessons with fewer than #{Huayu::CourseTasks::TARGET} exercises",
  short.map { |lesson| "#{lesson["number"]} #{lesson["slug"]}: #{lesson["exercises"].size}" }
)
listed("tasks of an unknown kind", builder.unknown_kinds.uniq)
listed("authored tasks that could not be built", builder.problems.uniq)
listed("lessons with no line that fits a word order task", builder.unplaced_orders.uniq)
listed("vocabulary words with no lexeme to link to", unlinked)
listed("blocks, targets, links or recycled words that fail the course check", Huayu::CourseCheck.new(data).call)
