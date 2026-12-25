#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "lib/pruning"

THRESHOLD = Float(ENV.fetch("BIGRAM_THETA", "0"))
MIN_COUNT = Integer(ENV.fetch("BIGRAM_MIN", "4"))

bigrams, history, preceders, total, stored = Pruning.load_counts
discount = stored || Pruning.discounts(bigrams)
continuation = Pruning.continuation_table(preceders)
scored, = Pruning.deltas(bigrams, history, continuation, discount, total)
scored.sort_by! { |row| row[0] }

kept = Hash.new { |memo, key| memo[key] = {} }
spent_kept = Hash.new(0.0)
dropped = 0

scored.each do |delta, context, token, value|
  if delta < THRESHOLD || bigrams[[context, token]] < MIN_COUNT
    dropped += 1
    next
  end

  kept[context][token] = value
  spent_kept[context] += value
end

final_weights = history
  .filter_map { |context, count|
    [context, [1.0 - spent_kept.fetch(context, 0.0), 1e-12].max] if count.positive?
  }
  .to_h

by_context = kept.to_h { |context, row| [context, row.transform_values { |value| value.round(10) }.sort.to_h] }

out = {
  "bigram" => by_context.sort.to_h,
  "continuation" => continuation.transform_values { |value| value.round(12) }.sort.to_h,
  "discount" => discount.round(6),
  "lambda" => final_weights.transform_values { |value| value.round(10) }.sort.to_h,
  "theta" => THRESHOLD,
  "tokens" => total
}

target = Corpus.write_json(Corpus.data("huayu/bigram_frequency.json"), out)

survived = by_context.each_value.sum(&:size)
Corpus.say(format("discount D = %.6f, threshold θ = %g", discount, THRESHOLD))
Corpus.report("bigrams", scored: scored.length, dropped: dropped, kept: survived)
Corpus.report("contexts", total: by_context.size, continuations: continuation.size)
Corpus.report("file", megabytes: (target.size / 1024.0 / 1024).round(1), path: target.basename)
