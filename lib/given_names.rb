# frozen_string_literal: true

class GivenNames
  LABELS = %w[zh-tw zh-hant zh].freeze
  COHORTS = {"elder" => ...1960, "middle" => 1960...1980, "young" => 1980...1995, "recent" => 1995..}.freeze
  GIVEN_LENGTH = 2
  MIN_SEXED = 5
  MIN_PAIR = 3
  CONTOURS = 60
  HAN = /\A[\u{3400}-\u{9FFF}\u{20000}-\u{3FFFF}]{2,4}\z/

  Person = Data.define(:surname, :given, :cohort, :sex)

  def initialize(surnames:, simplified:)
    @surnames = surnames
    @simplified = simplified
  end

  def label(labels)
    LABELS.filter_map { |tag| labels[tag] if labels[tag]&.match?(HAN) }.find do |name|
      name.each_char.none? { |char| @simplified.include?(char) }
    end
  end

  def person(labels:, born:, sex:)
    name = label(labels) or return
    surname, given = split(name)
    cohort = COHORTS.find { |_, years| born && years.cover?(born) }&.first
    return unless cohort && given&.length == GIVEN_LENGTH

    Person.new(surname:, given:, cohort:, sex:)
  end

  def split(name)
    size = name.length == 4 ? 2 : 1
    surname = name[0, size]
    [surname, name[size..]] if @surnames.include?(surname)
  end

  def characters(people)
    sizes = sizes(people)
    people
      .flat_map { |person| person.given.each_char.with_index.map { |char, index| [char, index, person] } }
      .group_by(&:first)
      .transform_values { |rows| counts(rows, sizes) }
  end

  def sizes(people)
    tally = people.map(&:cohort).tally
    COHORTS.keys.to_h { |cohort| [cohort, tally.fetch(cohort, 0)] }
  end

  def pairs(people)
    first, second = [0, 1].map { |index| people.map { |person| person.given[index] }.tally }
    people
      .map(&:given)
      .tally
      .select { |_, count| count >= MIN_PAIR }
      .map { |text, count|
        {"text" => text, "count" => count, "pmi" => strength(count, first[text[0]], second[text[1]], people.size)}
      }
      .select { |row| row["pmi"].positive? }
      .sort_by { |row| [-row["pmi"], row["text"]] }
  end

  def contours(people, surname_tones, tones)
    people
      .filter_map { |person|
        shape = [surname_tones[person.surname], *person.given.each_char.map { |char| tones[char] }]
        shape.join("-") if shape.all?
      }
      .tally
      .sort_by { |text, count| [-count, text] }
      .first(CONTOURS)
      .map { |text, count| {"text" => text, "count" => count} }
  end

  private

  def strength(count, first, second, total) = Math.log2(count * total / (first * second).to_f).round(3)

  def counts(rows, sizes)
    first = rows.count { |_, index, _| index.zero? }
    male = rows.count { |_, _, person| person.sex == "male" }
    female = rows.count { |_, _, person| person.sex == "female" }
    cohorts = rows.map { |_, _, person| person.cohort }.tally
    {
      "first" => first,
      "second" => rows.size - first,
      "count" => rows.size,
      "male" => male,
      "female" => female,
      "lean" => (male + female >= MIN_SEXED ? (male.to_f / (male + female)).round(3) : nil),
      "cohorts" => sizes.to_h { |name, size|
        [name, size.zero? ? 0.0 : (1000.0 * cohorts.fetch(name, 0) / size).round(2)]
      }
    }
  end
end
