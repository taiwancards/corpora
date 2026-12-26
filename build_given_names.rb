#!/usr/bin/env ruby
# frozen_string_literal: true

require "twfilter"

require_relative "lib/corpus"
require_relative "lib/given_names"
require_relative "lib/http"

ENDPOINT = "https://query.wikidata.org/sparql"
HEADERS = {"Accept" => "application/sparql-results+json", "User-Agent" => "given-name-statistics/1.0"}.freeze
QUERY = <<~SPARQL
  SELECT ?person ?name (LANG(?name) AS ?tag) ?born ?sex WHERE {
    ?person wdt:P31 wd:Q5; wdt:P27 wd:Q865; rdfs:label ?name.
    FILTER(LANG(?name) IN ("zh-tw", "zh-hant", "zh"))
    OPTIONAL { ?person wdt:P569 ?born }
    OPTIONAL { ?person wdt:P21 ?sex }
  }
SPARQL
SEXES = {"Q6581097" => "male", "Q6581072" => "female"}.freeze
CACHE = Corpus.corpora("wikidata", "taiwan_people.json")
PATH = Corpus.data("huayu/taiwan_names.json")
KEYS = %w[text first second count zhuyin pinyin tone strokes en ru vi de ind ja fields male female lean cohorts].freeze
LISTED = 3
MARKS = {"ˊ" => 2, "ˇ" => 3, "ˋ" => 4, "˙" => 5}.freeze

def tone(zhuyin) = zhuyin && MARKS.fetch(zhuyin[/[ˊˇˋ˙]/], 1)

def people(names)
  unless CACHE.exist?
    Corpus.write_json(CACHE, Http.json(Http.query(ENDPOINT, query: QUERY), headers: HEADERS, timeout: 180))
  end

  Corpus.read_json(CACHE).dig("results", "bindings").group_by { |row| row["person"]["value"] }.filter_map do |_, rows|
    names.person(
      labels: rows.to_h { |row| [row["tag"]["value"], row["name"]["value"]] },
      born: rows.filter_map { |row| row.dig("born", "value")&.slice(/\A\d{4}/)&.to_i }.min,
      sex: rows.filter_map { |row| SEXES[row.dig("sex", "value").to_s.split("/").last] }.first
    )
  end
end

data = Corpus.read_json(PATH)
rows = data["characters"].to_h { |row| [row["text"], row] }
tones = data["surnames"].to_h { |row| [row["text"], tone(row["zhuyin"])] }
names = GivenNames.new(surnames: tones.keys.to_set, simplified: TWFilter::Tables.rows("simplified_only.txt").to_set)
counted = people(names)
found = names.characters(counted)

characters = found
  .slice(*rows.keys)
  .map { |text, counts| rows[text].merge(counts).then { |row| row.slice(*KEYS & row.keys) } }
  .sort_by { |row| [-row["count"], row["text"]] }
data["characters"] = characters
data["pairs"] = names.pairs(counted).select { |row| row["text"].each_char.all? { |char| rows.key?(char) } }
data["contours"] = names.contours(counted, tones, rows.transform_values { |row| row["tone"] })
data["meta"].merge!(
  "people" => counted.size,
  "parsed" => counted.size,
  "cohorts" => names.sizes(counted),
  "given_people" => counted.size,
  "male" => counted.count { |person| person.sex == "male" },
  "female" => counted.count { |person| person.sex == "female" }
)
PATH.write(JSON.pretty_generate(data)) if ARGV.include?("--write")

bare = found.except(*rows.keys).select { |_, counts| counts["count"] >= LISTED }.sort_by { |_, counts|
  -counts["count"]
}
Corpus.report("given names", people: counted.size, characters: characters.size, pairs: data["pairs"].size)
Corpus.say("not described yet: #{bare.map { |text, counts| "#{text} #{counts["count"]}" }.join(", ")}")
Corpus.say("no longer attested: #{(rows.keys - found.keys).join}")
