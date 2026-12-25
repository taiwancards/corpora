# frozen_string_literal: true

require "json"

ROOT = ENV.fetch("CANGJIE_ROOT") { File.expand_path("..", __dir__) }
SOURCE = File.join(ROOT, "corpora/cangjie")
LOOKUP = File.join(ROOT, "storage/json/cangjie5.json")
INDEX = ENV.fetch("CANGJIE_INDEX") { File.join(ROOT, "data/huayu/cangjie_index.json") }
STROKES = File.join(ROOT, "data/dictionaries/moe_strokes/graphics.txt")
TARGET = ENV.fetch("CANGJIE_TARGET") { File.join(ROOT, "data/huayu/cangjie_lessons.json") }
PARTIAL = ENV["CANGJIE_PARTIAL"] == "1"

require File.join(ROOT, "app/services/huayu/cangjie")

module CangjieCourse
  KEYS = Huayu::Cangjie::KEYS
  LOCALES = {"ru" => "ru", "vi" => "vi", "de" => "de", "ind" => "id", "ja" => "ja"}.freeze
  PUNCTUATION = "，。？！、「」"
  CORE = 120
  EXAM = %w[Novice1 Novice2 A1].freeze
  TEXT_FIELDS = %w[title lede text name hook lead question why gloss cut punctuation].freeze

  def self.read(name) = JSON.parse(File.read(File.join(SOURCE, name)))

  class Texts
    attr_reader :used

    def initialize
      @tables = LOCALES.to_h do |stored, file|
        path = File.join(SOURCE, "texts/#{file}.json")
        [stored, File.exist?(path) ? JSON.parse(File.read(path)) : {}]
      end

      @used = {}
    end

    def call(english)
      return if english.nil?

      @used[english] = true
      @tables.each_with_object({"en" => english}) do |(stored, table), row|
        row[stored] = table[english] if table[english]
      end
    end

    def missing = @tables.transform_values { |table| @used.keys - table.keys }
    def stale = @tables.transform_values { |table| table.keys - @used.keys }
  end

  class Table
    attr_reader :index

    def initialize
      @index = JSON.parse(File.read(INDEX))
      @rows = @index.values.flatten.to_h { |row| [row["char"], row] }
      @codes = Hash.new { |memo, key| memo[key] = [] }
      @chars = JSON.parse(File.read(LOOKUP))
      @chars.each { |code, chars| chars.each { |char| @codes[char] << code unless code.start_with?("x") } }
    end

    def code(char) = @rows.dig(char, "code")
    def known?(char) = @rows.key?(char)
    def codes(char) = [code(char), *(@codes[char] - [code(char)])]
    def rank(char) = @rows.dig(char, "rank") || Float::INFINITY
    def rows = @rows.values

    def mates(char)
      same = rows.select { |row| row["code"] == code(char) }.map { |row| row["char"] }
      same.sort_by { |other| [rank(other), other] }
    end
  end

  class Quiz
    PLAN = {"keys" => {type: 6, key: 2, choose: 4, line: 2}, "rules" => {type: 6, key: 0, choose: 6, line: 2}}.freeze

    def initialize(lessons, chars, shared, table)
      @lessons = lessons
      @chars = chars
      @table = table
      @near = Hash.new { |memo, key| memo[key] = [] }
      shared["confusables"].each do |row|
        row["keys"].permutation(2) { |left, right| @near[left] |= [right] }
      end

      @groups = shared["groups"]
    end

    def call(lesson, position)
      return [] if lesson["quiz"].nil? || lesson["slug"] == "setup"

      @random = Random.new(lesson["slug"].sum)
      plan = PLAN.fetch(lesson["key"] ? "keys" : "rules")
      choices = lesson["quiz"].fetch("choose", []).uniq { |row| row["char"] || row["shape"] }.first(plan[:choose])
      @asked = choices.filter_map { |row| row["char"] }
      [
        *types(lesson, position, plan[:type]),
        *shapes(lesson, position, plan[:key]),
        *choices.map { |row| {"kind" => "choose", **row} },
        *lines(lesson, plan[:line])
      ].then { |tasks| spread(tasks) }
    end

    private

    def typed(lesson) = CangjieCourse.blocks(lesson, "try").flat_map { |block| block["chars"] }.uniq

    def types(lesson, position, count)
      own = typed(lesson).select { |char| @chars.dig(char, "code").to_s.size > 1 } - @asked
      earlier = @lessons.first(position).map { |row| typed(row) - own - @asked }.reject(&:empty?)
      review = [earlier[-1], earlier[-3], earlier.sample(random: @random)].compact.filter_map do |pool|
        pool.sort_by { |char| @table.rank(char) }.first(8).sample(random: @random)
      end

      review = review.uniq.first(own.size < 3 ? count - own.size : 2)
      picked = own.sort_by { |char| @table.rank(char) }.first(count - review.size) + review
      rest = (earlier.flatten - picked).sort_by { |char| @table.rank(char) }
      (picked + rest).uniq.first(count).map { |char| {"kind" => "type", "char" => char} }
    end

    def shapes(lesson, position, count)
      return [] if count.zero?

      own = rows(lesson).select { |row| row["key"] == lesson["key"] }.sample(1, random: @random)
      past = @lessons.first(position).flat_map { |row| rows(row) }
      near = past.select { |row| @near[lesson["key"]].include?(row["key"]) }
      (own + (near.any? ? near : past).sample(count - own.size, random: @random)).map { |row| shape(row, lesson) }
    end

    def rows(lesson)
      CangjieCourse
        .blocks(lesson, "shapes")
        .flat_map { |block| block["rows"] }
        .map { |row| {"key" => lesson["key"], **row} }
    end

    def shape(row, lesson)
      family = @groups.find { |group| group["keys"].include?(row["key"]) }["keys"]
      pool = (@near[row["key"]] + family + lesson["taught"].chars).uniq & lesson["taught"].chars
      options = ([row["key"]] + (pool - [row["key"]]).first(3)).shuffle(random: @random)
      {
        "kind" => "key",
        "shape" => row.slice("from", "strokes"),
        "options" => options.map { |key| {"key" => key} },
        "answer" => options.index(row["key"]),
        "why" => row["hook"]
      }
    end

    def lines(lesson, count)
      pool = lesson["words"].to_a + CangjieCourse.blocks(lesson, "line").flat_map { |block| block["items"] }
      pool.select { |item| item["text"].size <= 5 }.sample(count, random: @random).map do |item|
        {"kind" => "line", "items" => [item]}
      end
    end

    def spread(tasks)
      kinds = tasks.group_by { |task| task["kind"] }.values.sort_by { |rows| -rows.size }
      kinds
        .flat_map { |rows| rows.each_with_index.map { |task, slot| [(slot + 0.5) / rows.size, task] } }
        .sort_by
        .with_index { |(place, _), order| [place, order] }
        .map(&:last)
    end
  end

  def self.blocks(lesson, kind)
    walk = -> (rows) { rows.to_a.flat_map { |row| [row, *walk.call(row["blocks"])] } }
    walk.call(lesson["blocks"]).select { |row| row["kind"] == kind }
  end

  class Build
    attr_reader :problems, :texts

    def initialize
      @problems = []
      @texts = Texts.new
      @table = Table.new
      @shared = CangjieCourse.read("shared.json")
      parts = %w[a b].select { |half| File.exist?(File.join(SOURCE, "lessons_#{half}.json")) }
      @lessons = parts.flat_map { |half| CangjieCourse.read("lessons_#{half}.json") }
      @chars = {}
      parts.each do |half|
        CangjieCourse.read("chars_#{half}.json").each do |char, row|
          @problems << "#{char}: explained twice" if @chars.key?(char)
          @chars[char] ||= row
        end
      end

      @japan = File.exist?(File.join(SOURCE, "japan.json")) ? CangjieCourse.read("japan.json") : {}
      @problems << "notes without a character: #{(@japan.keys - @chars.keys).join}" if (@japan.keys - @chars.keys).any?
      @outlines = {}
    end

    def call
      number
      check
      quiz = Quiz.new(@lessons, @chars, @shared, @table)
      tasks = @lessons.each_with_index.map { |lesson, position| quiz.call(lesson, position) }
      @wanted = wanted(tasks)
      load_outlines
      @wanted.each { |char| check_strokes(char) if @chars.key?(char) }
      check_shapes(tasks)
      payload(tasks)
    end

    private

    def number
      taught = +""
      @lessons.each_with_index do |lesson, position|
        taught << lesson.fetch("teaches", lesson["key"].to_s).delete(taught.empty? ? " " : taught)
        lesson["id"] = position + 1
        lesson["taught"] = taught.dup
      end

      slugs = @lessons.map { |lesson| lesson["slug"] }
      strays = @shared["rule_lessons"].values - slugs
      @problems << "rules without a lesson: #{strays.join(", ")}" if strays.any? && !PARTIAL
      @problems << "slugs repeat: #{slugs.tally.select { |_, count| count > 1 }.keys}" if slugs.uniq.size != slugs.size
      late = KEYS.keys - ["z"] - taught.chars
      @problems << "keys missing: #{late.join}" if late.any? && !PARTIAL
    end

    def lines(lesson)
      lesson["words"].to_a + CangjieCourse.blocks(lesson, "line").flat_map { |block| block["items"] }
    end

    def check
      @chars.each do |char, row|
        @problems << "#{char}: code #{row["code"]}, table #{@table.code(char)}" if row["code"] != @table.code(char)
        @problems << "#{char}: #{row["parts"].size} parts for #{row["code"]}" if row["parts"].size != row["code"].size
        @problems << "#{char}: unknown rule #{row["rule"]}" unless @shared["rules"].key?(row["rule"])
        other = row.dig("not", "code")
        @problems << "#{char}: the wrong code #{other} is accepted" if other && @table.codes(char).include?(other)
        @problems << "#{char}: no wrong split" if other.nil? && row["code"].chars.uniq.size > 1
        size = [row["cut"], row["why"], row.dig("not", "text")].compact.sum { |text| text.split.size }
        @problems << "#{char}: #{size} words" if size > 50
      end

      @lessons.each { |lesson| check_lesson(lesson) }
    end

    def check_lesson(lesson)
      slug = lesson["slug"]
      setup = slug == "setup" ? %w[作 面] : []
      tried = CangjieCourse.blocks(lesson, "try").flat_map { |block| block["chars"] }
      tried.each { |char|
        @problems << "#{slug}: #{char} has no explanation" unless @chars.key?(char) || setup.include?(char)
      }
      (tried - setup).each { |char| typeable(slug, char, lesson["taught"]) }
      lines(lesson).each do |item|
        (item["text"].chars - PUNCTUATION.chars - setup).each { |char|
          typeable("#{slug} #{item["text"]}", char, lesson["taught"])
        }
      end

      [*CangjieCourse.blocks(lesson, "choose"), *lesson.dig("quiz", "choose")].each { |row|
        check_choice(slug, row, lesson)
      }
    end

    def typeable(place, char, taught)
      return @problems << "#{place}: #{char} is not in the list" unless @table.known?(char)

      late = @table.code(char).chars - taught.chars - ["x"]
      @problems << "#{place}: #{char} needs #{late.join}" if late.any?
    end

    def check_choice(slug, row, lesson)
      options = row["options"].to_a
      place = "#{slug} choose #{row["char"] || row.dig("shape", "from")}"
      @problems << "#{place}: answer out of range" unless options[row["answer"].to_i]
      @problems << "#{place}: an option without a reason" unless options.all? { |option| option["why"] }
      typeable(place, row["char"], lesson["taught"]) if row["char"] && row["ask"] == "reading"
      return unless row["ask"] == "reading"

      right = options[row["answer"]]["code"]
      @problems << "#{place}: answer #{right}, table #{@table.code(row["char"])}" if right != @table.code(row["char"])
      extra = options.each_with_index.count { |option, slot|
        slot != row["answer"] && @table.codes(row["char"]).include?(option["code"])
      }
      @problems << "#{place}: two right answers" if extra.positive?
    end

    def drawn(lesson, tasks)
      rows = [
        *CangjieCourse.blocks(lesson, "shapes").flat_map { |block| block["rows"] },
        *[*CangjieCourse.blocks(lesson, "choose"), *lesson.dig("quiz", "choose"), *tasks].filter_map { |row|
          row["shape"]
        }
      ]
      rows +
        [*CangjieCourse.blocks(lesson, "choose"), *lesson.dig("quiz", "choose")]
          .select { |row| row["ask"] == "cut" }
          .map { |row|
            {"from" => row["char"], "strokes" => row["options"].flat_map { |option| option["cut"].flatten }.uniq}
          }
    end

    def wanted(tasks)
      chars = @lessons.each_with_index.flat_map do |lesson, position|
        [
          *CangjieCourse.blocks(lesson, "try").flat_map { |block| block["chars"] },
          *lines(lesson).flat_map { |item| item["text"].chars },
          *CangjieCourse.blocks(lesson, "choose").filter_map { |row| row["char"] },
          *lesson.dig("quiz", "choose").to_a.filter_map { |row| row["char"] },
          *CangjieCourse.blocks(lesson, "shapes").flat_map { |block| block["rows"].flat_map { |row| row["chars"] } },
          *drawn(lesson, tasks[position]).map { |row| row["from"] }
        ]
      end

      (chars + top + @chars.keys).uniq - PUNCTUATION.chars
    end

    def top
      @top ||= CangjieCourse.read("top.json")
    end

    def load_outlines
      needed = @wanted.to_h { |char| [char, true] }
      File.foreach(STROKES) do |line|
        next unless needed.key?(line[14])

        row = JSON.parse(line)
        @outlines[row["character"]] = row["strokes"]
      end

      (@wanted - @outlines.keys).each { |char| @problems << "#{char}: no outline" }
    end

    def check_strokes(char)
      total = @outlines[char]&.size or return

      row = @chars[char]
      used = row["parts"].reject { |part| part["shared"] }.flat_map { |part| part["strokes"] } + row["dropped"].to_a
      @problems << "#{char}: empty part" if row["parts"].any? { |part| part["strokes"].empty? }
      @problems << "#{char}: strokes #{used.sort.inspect} of #{total}" if used.sort != (1..total).to_a
    end

    def check_shapes(tasks)
      @lessons.each_with_index do |lesson, position|
        drawn(lesson, tasks[position]).each do |row|
          total = @outlines[row["from"]]&.size.to_i
          bad = row["strokes"].to_a.reject { |stroke| stroke.between?(1, total) }
          if bad.any? || row["strokes"].to_a.empty?
            @problems << "#{lesson["slug"]}: #{row["from"]} strokes #{row["strokes"].inspect} of #{total}"
          end
        end
      end
    end

    def localized(value, field = nil)
      case value
      when Hash
        value.to_h { |key, item| [key, localized(item, key)] }
      when Array
        value.map { |item| localized(item, field == "steps" ? "text" : nil) }
      when String
        TEXT_FIELDS.include?(field) ? @texts.call(value) : value
      else
        value
      end
    end

    def line_items(rows)
      rows.to_a.map { |item| {"text" => item["text"], "gloss" => @texts.call(item["gloss"])} }
    end

    def block(row)
      case row["kind"]
      when "line"
        localized(row.except("items")).merge("items" => line_items(row["items"]))
      when "details"
        localized(row.except("blocks")).merge("blocks" => row["blocks"].map { |item| block(item) })
      else
        localized(row)
      end
    end

    def character(char)
      row = {"codes" => @table.codes(char), "mates" => @table.mates(char), "strokes" => @outlines[char]}
      entry = @chars[char]
      return row if entry.nil?

      parts = entry["parts"].each_with_index.map do |part, slot|
        {"key" => entry["code"][slot], **part, "name" => @texts.call(part["name"])}
      end

      row
        .merge(
          "parts" => parts,
          "dropped" => entry["dropped"].to_a,
          "rule" => entry["rule"],
          "cut" => @texts.call(entry["cut"]),
          "why" => @texts.call(entry["why"]),
          "not" => entry["not"] && {"code" => entry["not"]["code"], "text" => @texts.call(entry["not"]["text"])},
          "note" => @texts.call(entry["note"]),
          "japan" => @japan[char]
        )
        .compact
    end

    def pool(chars) = chars.map { |char| {"char" => char, "codes" => @table.codes(char)} }

    def payload(tasks)
      exam = @table
        .rows
        .select { |row| EXAM.include?(row["level"]) }
        .sort_by { |row| [EXAM.index(row["level"]), row["rank"] || Float::INFINITY] }
      {
        "stages" => @shared["stages"].map { |row| {"id" => row["id"], **@texts.call(row["name"])} },
        "groups" => @shared["groups"].map { |row| {**row.slice("id", "zh", "keys"), **@texts.call(row["name"])} },
        "rules" => @shared["rules"].transform_values { |name| @texts.call(name) },
        "rule_lessons" => @shared["rule_lessons"],
        "confusables" => @shared["confusables"].map { |row|
          {"keys" => row["keys"], "text" => @texts.call(row["text"])}
        },
        "core" => pool(top.first(CORE)),
        "exam" => pool(exam.map { |row| row["char"] }),
        "top" => top,
        "chars" => @wanted.to_h { |char| [char, character(char)] },
        "lessons" => @lessons.each_with_index.map { |lesson, position| assemble(lesson, tasks[position]) }
      }
    end

    def assemble(lesson, tasks)
      {
        **lesson.slice("id", "slug", "stage", "key"),
        "letter" => lesson["key"] && KEYS.fetch(lesson["key"]),
        "title" => @texts.call(lesson["title"]),
        "lede" => @texts.call(lesson["lede"]),
        "blocks" => lesson["blocks"].map { |row| block(row) },
        "words" => line_items(lesson["words"]),
        "quiz" => tasks.map { |row| block(row) },
        "index" => @table.index[lesson["key"].to_s].to_a.map { |row| row.slice("char", "code", "level") },
        "taught" => lesson["taught"]
      }.compact
    end
  end
end

build = CangjieCourse::Build.new
payload = build.call
missing = build.texts.missing.transform_values(&:size)
stale = build.texts.stale.transform_values(&:size)
puts(
  "#{payload["lessons"].size} lessons, #{payload["chars"].count { |_, row| row["parts"] }} explained characters, #{build.texts.used.size} texts, missing #{missing}, stale #{stale}"
)
if ENV["CANGJIE_TEXTS"]
  File.write(ENV["CANGJIE_TEXTS"], "#{JSON.pretty_generate(build.texts.used.keys)}\n")
end

build.problems << "texts missing: #{missing}" if missing.values.any?(&:positive?) && !PARTIAL
if build.problems.any?
  warn("#{build.problems.size} problems:")
  build.problems.each { |line| warn("  #{line}") }
  abort("#{TARGET} not written") unless PARTIAL
end

File.write(TARGET, "#{JSON.generate(payload)}\n")
puts("#{File.size(TARGET) / 1024} KB -> #{TARGET}")
