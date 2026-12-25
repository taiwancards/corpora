# frozen_string_literal: true

require_relative "corpus"

module Forked
  def self.workers = Integer(ENV.fetch("TWC_WORKERS", "1"))

  def self.shards(size)
    count = [workers, size].min.clamp(1..)
    Array.new(count) { |index| (index...size).step(count).to_a }
  end

  def self.map(size)
    return [yield((0...size).to_a)] if workers <= 1

    Corpus.fork_map(shards(size)) { |shard| yield(shard) }
  end
end
