# frozen_string_literal: true

require "json"
require "open3"

require_relative "geometry"
require_relative "text"

module Tocfl
  class Marks
    PATH = %r{<path([^>]*?)/>}m
    NUMBER = /-?\d+(?:\.\d+)?(?:e-?\d+)?/

    def initialize(document)
      @document = document
      @pages = {}
    end

    def runs(page, tokens)
      return [] if tokens.empty?

      shapes = shapes(page)
      left = tokens.map(&:x0).min
      right = tokens.map(&:x1).max
      rules = shapes[:rules].select { |x0, x1, _y| x0 >= left - 8 && x1 <= right + 8 }
      chars = tokens.flat_map { |token| characters(token) }
      %w[underline bold].flat_map do |kind|
        flags = chars.map do |char, box|
          kind == "underline" ? underlined?(box, rules) : bold?(box, shapes[:strokes], char.match?(/\p{P}/))
        end

        bridge(chars.map(&:first), flags)
        collect(chars.map(&:first), flags, kind)
      end
    end

    private

    def bridge(chars, flags)
      chars.each_index do |index|
        next if flags[index] || !chars[index].match?(/\p{P}/)

        flags[index] = index.positive? && flags[index - 1] && flags[index + 1] ? true : flags[index]
      end
    end

    def collect(chars, flags, kind)
      found = []
      start = nil
      (chars.size + 1).times do |index|
        if index < chars.size && flags[index]
          start ||= index
          next
        end

        next unless start

        lead = chars[start...index].join[/\A[\s\p{P}]*/].size
        run = chars[(start + lead)...index].join.strip.gsub(/[」』）)]+\z/, "")
        start += lead
        if run.match?(/[\p{Han}\p{L}]/) && !run.match?(/\A(\d{1,3}|[IVX]{1,4}|[ⅠⅡⅢⅣⅤ])\z/)
          found << [chars[[start - CONTEXT, 0].max...start].join, run, kind]
        end

        start = nil
      end

      found
    end

    CONTEXT = 4
    private_constant :CONTEXT

    def characters(token)
      chars = token.text.chars
      total = [chars.sum { |char| Text.weight(char) }, 0.5].max
      unit = token.box.width / total
      x = token.x0
      chars.map do |char|
        width = unit * Text.weight(char)
        box = Box.new(x, token.y0, x + width, token.y1)
        x += width
        [char, box]
      end
    end

    def underlined?(box, rules)
      rules.any? do |x0, x1, y|
        y.between?(box.y1 - 6, box.y1 + 5) && [x1, box.x1].min - [x0, box.x0].max > 0.5 * box.width
      end
    end

    def bold?(box, strokes, mark)
      share = mark ? MARK_SHARE : GLYPH_SHARE
      strokes.any? do |x0, y0, x1, y1|
        [y1, box.y1].min - [y0, box.y0].max > (mark ? 0 : 3) && [x1, box.x1].min - [x0, box.x0].max > share * box.width
      end
    end

    GLYPH_SHARE = 0.5
    private_constant :GLYPH_SHARE
    MARK_SHARE = 0.1
    private_constant :MARK_SHARE

    def shapes(page)
      @pages[page] ||= begin
        file = File.join(@document.cache_dir, "p#{page}-marks.json")
        File.write(file, JSON.generate(parse(svg(page)))) unless File.exist?(file)

        JSON.parse(File.read(file), symbolize_names: true)
      end
    end

    def svg(page)
      out, _err, status = Open3.capture3(
        "pdftocairo",
        "-svg",
        "-f",
        page.to_s,
        "-l",
        page.to_s,
        @document.path,
        "-"
      )
      status.success? ? out : ""
    end

    def parse(svg)
      body = svg.split("</defs>", 2).last.to_s
      rules = []
      strokes = []
      body.scan(PATH).each do |(attributes)|
        path = attributes[/ d="([^"]*)"/, 1]
        next unless path

        points = transform(path.scan(NUMBER).map(&:to_f).each_slice(2).select { |pair| pair.size == 2 }, attributes)
        next if points.empty?

        xs = points.map(&:first)
        ys = points.map(&:last)
        width = xs.max - xs.min
        height = ys.max - ys.min
        curved = path.include?("C")
        if !curved && path.size <= 400 && width > 6 && height < 2.0
          rules << [xs.min, xs.max, (ys.sum / ys.size)]
        elsif attributes.include?("fill=\"none\"") && attributes.include?("stroke-width")
          strokes << [xs.min, ys.min, xs.max, ys.max]
        end
      end

      {rules: rules, strokes: strokes}
    end

    def transform(points, attributes)
      matrix = attributes[/transform="matrix\(([^)]*)\)"/, 1]
      return points unless matrix

      a, b, c, d, e, f = matrix.split(/[ ,]+/).map(&:to_f)
      points.map { |x, y| [(a * x) + (c * y) + e, (b * x) + (d * y) + f] }
    end
  end
end
