#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "lib/pruning"
require_relative "lib/forked"

EM_MIN = Integer(ENV.fetch("BIGRAM_EM_MIN", "2"))
ROUNDS = Integer(ENV.fetch("BIGRAM_ROUNDS", "3"))

def kneser_ney(bigrams, history, preceders, minimum)
  discount = Pruning.discounts(bigrams)
  continuation_total = preceders.each_value.sum(&:size)
  continuation = preceders.transform_values { |set| set.size / continuation_total.to_f }

  table = {}
  spent = Hash.new(0.0)

  bigrams.each do |(context, token), count|
    next if count < minimum

    value = [count - discount, 0.0].max / history[context]
    next unless value.positive?

    (table[token] ||= {})[context] = value
    spent[context] += value
  end

  weights = history.each_with_object({}) do |(context, count), memo|
    memo[context] = [1.0 - spent.fetch(context, 0.0), 0.0].max if count.positive?
  end

  [discount, table, weights, continuation]
end

def bigram_shard(runs, &splitter)
  bigrams = Hash.new(0)
  history = Hash.new(0)
  preceders = {}
  total = 0

  runs.each do |run|
    pieces = splitter.call(run)
    next if pieces.empty?

    previous = BigramModel::START
    pieces.each do |token|
      bigrams[[previous, token]] += 1
      history[previous] += 1
      (preceders[token] ||= Set.new) << previous
      previous = token
      total += 1
    end
  end

  bigrams.default = nil
  history.default = nil
  [bigrams, history, preceders, total]
end

def count_bigrams(runs, &splitter)
  bigrams = Hash.new(0)
  history = Hash.new(0)
  preceders = Hash.new { |memo, key| memo[key] = Set.new }
  total = 0

  partials = Forked.map(runs.length) do |shard|
    bigram_shard(runs.values_at(*shard), &splitter)
  end

  partials.each do |shard_bigrams, shard_history, shard_preceders, shard_total|
    shard_bigrams.each { |key, count| bigrams[key] += count }
    shard_history.each { |context, count| history[context] += count }
    shard_preceders.each { |token, set| preceders[token].merge(set) }
    total += shard_total
  end

  [bigrams, history, preceders, total]
end

words, = Segmenter.vocabulary(Corpus.corpora("segvocab.json"))
limit = Segmenter.max_word(words)
model = BigramModel.unigram_model(limit)
unigram = BigramModel.unigram_probabilities

runs = Corpus
  .data("corpora/sentences")
  .glob("*.json")
  .sort
  .flat_map { |path| Corpus.read_json(path).flat_map { |text| text.scan(Segmenter::CORPUS_HAN_RUN) } }

Corpus.report("runs", total: runs.length)

bigrams, history, preceders, total = count_bigrams(runs) { |run| Segmenter.segment(run, words, model) }
Corpus.report("pass 0 (unigram)", tokens: total, bigrams: bigrams.size)

ROUNDS.times do |step|
  discount, table, weights, continuation = kneser_ney(bigrams, history, preceders, EM_MIN)
  current = BigramModel::Model.new(table:, weights:, continuation:, unigram:)

  bigrams, history, preceders, total = count_bigrams(runs) { |run|
    BigramModel.viterbi(run, words, current, limit, 0.0)
  }

  Corpus.say(
    format("pass %d (bigram): tokens %d, bigrams %d, D %.4f", step + 1, total, bigrams.size, discount)
  )
end

payload = {
  "bigrams" => bigrams.to_h { |(context, token), count| ["#{context}\t#{token}", count] },
  "history" => history,
  "preceders" => preceders.transform_values(&:size),
  "total" => total
}

target = Corpus.write_json(Corpus.corpora("bigram_counts.json"), payload)
Corpus.report("counts saved", bigrams: bigrams.size, megabytes: (target.size / 1024.0 / 1024).round(1))
Corpus.say("next: corpora/prune_bigrams.rb")
