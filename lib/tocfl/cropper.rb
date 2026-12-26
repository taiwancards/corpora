# frozen_string_literal: true

require "fileutils"
require "open3"

require_relative "document"
require_relative "crop_check"

module Tocfl
  class Cropper
    SCALE = Document::OUTPUT_DPI / 72.0
    QUALITY = "78"
    REACH = 90
    MARK_PAD = 1.5

    Placed = Data.define(:document, :page, :pixels, :width, :height)

    attr_reader :written, :placed

    def initialize(document, directory)
      @document = document
      @directory = directory
      @written = {}
      @placed = {}
      FileUtils.mkdir_p(directory)
    end

    def crop(page, box, name, pad: 3, foreign: [], own: [], absorb: true)
      return nil if box.nil?

      raster = @document.raster(page)
      width, height = png_size(raster)
      x0, y0, x1, y1 = fit(page, box, pad, foreign, own, width, height, absorb)
      x = x0
      y = y0
      w = x1 - x0
      h = y1 - y0
      return nil if w < 4 || h < 4

      file = File.join(@directory, "#{name}.webp")
      _stdout, stderr, status = Open3.capture3(
        "cwebp",
        "-quiet",
        "-q",
        QUALITY,
        "-m",
        "6",
        "-mt",
        "-crop",
        x.to_s,
        y.to_s,
        w.to_s,
        h.to_s,
        raster,
        "-o",
        file
      )
      raise "cwebp failed for #{name}: #{stderr}" unless status.success?

      @written[name] = File.size(file)
      @placed[name] = Placed.new(document: @document, page: page, pixels: [x, y, w, h], width: width, height: height)
      "img/#{name}.webp"
    end

    private

    def fit(page, box, pad, foreign, own, width, height, absorb)
      ink = @document.fine(page)
      core = pixels(box, width, height)
      masks = foreign.map { |token| pixels(token.box.pad(MARK_PAD), width, height) }
      limit = [
        [core[0] - (REACH * SCALE), 0].max.floor,
        [core[1] - (REACH * SCALE), 0].max.floor,
        [core[2] + (REACH * SCALE), width].min.ceil,
        [core[3] + (REACH * SCALE), height].min.ceil
      ]
      frame = Frame.new(ink, masks, limit)
      words = @document.words(page).map { |token| pixels(token.box.pad(1), width, height) }
      reach = (pad * SCALE).round + CropCheck::RING + 1
      rect = frame.retreat(frame.grow(core), core)
      rect = frame.absorb(rect, words, reach) if absorb
      own.each { |token| rect = frame.settle(rect, pixels(token.box.pad(MARK_PAD / 2), width, height)) }
      frame.pad(rect, (pad * SCALE).round)
    end

    def pixels(box, width, height)
      [
        [(box.x0 * SCALE).floor, 0].max,
        [(box.y0 * SCALE).floor, 0].max,
        [(box.x1 * SCALE).ceil, width].min,
        [(box.y1 * SCALE).ceil, height].min
      ]
    end

    def png_size(file)
      @sizes ||= {}
      @sizes[file] ||= File.binread(file, 24).byteslice(16, 8).unpack("NN")
    end
  end

  class Frame
    ROUNDS = 12
    RETREATS = 16
    SMALL_SIDE = 40
    ABSORB_ROUNDS = 12
    SPECK = 60
    RULE = 4

    def initialize(ink, masks, limit)
      @ink = ink
      @level = Document::FAINT_LEVEL
      @width = ink.width
      @masks = masks
      @limit = limit
      @content = {}
      @alien = {}
    end

    def grow(core)
      @core = core
      rect = core.dup
      ROUNDS.times do
        seeds = edge_pixels(rect).reject { |x, y|
          masked?(x, y) || @content.key?((y * @width) + x) || @alien.key?((y * @width) + x)
        }
        break if seeds.empty?

        grown = rect
        components(seeds).each do |bounds, pixels|
          next unless overlaps?(bounds, core)

          if beyond_reach?(bounds)
            pixels.each { |key| @alien[key] = true }
            next
          end

          pixels.each { |key| @content[key] = true }
          grown = union(grown, bounds)
        end

        break if grown == rect

        rect = grown
      end

      rect
    end

    def absorb(rect, words, reach)
      ABSORB_ROUNDS.times do
        seeds = ring(rect, reach).reject { |x, y| masked?(x, y) || inside?(words, x, y) }
        break if seeds.empty?

        grown = rect
        components(seeds).each do |bounds, pixels|
          next if beyond_reach?(bounds)

          width = bounds[2] - bounds[0]
          height = bounds[3] - bounds[1]
          speck = width <= SPECK && height <= SPECK
          rule = (height <= RULE && [bounds[2], rect[2]].min - [bounds[0], rect[0]].max > 0.5 * width) ||
            (width <= RULE && [bounds[3], rect[3]].min - [bounds[1], rect[1]].max > 0.5 * height)
          next unless speck || rule

          candidate = union(grown, bounds)
          taken = pixels.to_h { |key| [key, true] }
          next unless clean_border?(candidate, taken)

          pixels.each { |key| @content[key] = true }
          grown = candidate
        end

        break if grown == rect

        rect = grown
      end

      rect
    end

    def retreat(rect, _core)
      RETREATS.times do
        blob = edge_blob(rect)
        break unless blob

        bounds, pixels = blob
        moves = []
        moves << [0, bounds[2]] if bounds[0] <= rect[0]
        moves << [1, bounds[3]] if bounds[1] <= rect[1]
        moves << [2, bounds[0]] if bounds[2] >= rect[2]
        moves << [3, bounds[1]] if bounds[3] >= rect[3]
        best = moves.map { |side, value| [lost(rect, side, value), side, value] }.min
        if best.first.positive? && small?(bounds) && pixels.none? { |key| masked_key?(key) }
          pixels.each { |key| @content[key] = true }
          rect = union(rect, bounds)
        else
          rect = rect.dup.tap { |moved| moved[best[1]] = best[2] }
        end

        break if rect[0] >= rect[2] || rect[1] >= rect[3]
      end

      rect
    end

    def settle(rect, mark)
      overlap = [rect[2], mark[2]].min > [rect[0], mark[0]].max && [rect[3], mark[3]].min > [rect[1], mark[1]].max
      return rect unless overlap

      moves = [[0, mark[2]], [1, mark[3]], [2, mark[0]], [3, mark[1]]].select do |side, value|
        side < 2 ? value > rect[side] && value < rect[side + 2] : value < rect[side] && value > rect[side - 2]
      end

      free = moves.find { |side, value| lost(rect, side, value, mark).zero? }
      return rect.dup.tap { |moved| moved[free[0]] = free[1] } if free

      union(rect, mark)
    end

    def pad(rect, by)
      x0, y0, x1, y1 = rect
      by.times { x0.positive? && !any_dark?(x0 - 1, y0, x0, y1) ? x0 -= 1 : break }
      by.times { x1 < @ink.width && !any_dark?(x1, y0, x1 + 1, y1) ? x1 += 1 : break }
      by.times { y0.positive? && !any_dark?(x0, y0 - 1, x1, y0) ? y0 -= 1 : break }
      by.times { y1 < @ink.height && !any_dark?(x0, y1, x1, y1 + 1) ? y1 += 1 : break }
      [x0, y0, x1, y1]
    end

    private

    def dark?(x, y) = @ink.bytes.getbyte((y * @width) + x) < @level

    def masked?(x, y) = @masks.any? { |mx0, my0, mx1, my1| x >= mx0 && x < mx1 && y >= my0 && y < my1 }

    def content?(x, y)
      key = (y * @width) + x
      return false if @alien.key?(key)

      (x >= @core[0] && x < @core[2] && y >= @core[1] && y < @core[3] && !masked?(x, y)) || @content.key?(key)
    end

    def small?(bounds) = bounds[2] - bounds[0] <= SMALL_SIDE && bounds[3] - bounds[1] <= SMALL_SIDE

    def masked_key?(key)
      y, x = key.divmod(@width)
      masked?(x, y)
    end

    def lost(rect, side, value, spare = nil)
      x0, y0, x1, y1 = rect
      case side
      when 0
        count_content(x0, y0, value, y1, spare)
      when 1
        count_content(x0, y0, x1, value, spare)
      when 2
        count_content(value, y0, x1, y1, spare)
      else
        count_content(x0, value, x1, y1, spare)
      end
    end

    def count_content(x0, y0, x1, y1, spare = nil)
      (y0...y1).sum do |y|
        (x0...x1).count do |x|
          next false if spare && x >= spare[0] && x < spare[2] && y >= spare[1] && y < spare[3]

          dark?(x, y) && content?(x, y)
        end
      end
    end

    def clean_border?(rect, taken)
      x0, y0, x1, y1 = rect
      border = (x0...x1).flat_map { |x| [[x, y0], [x, y1 - 1]] } + (y0...y1).flat_map { |y| [[x0, y], [x1 - 1, y]] }
      blocking = border.select do |x, y|
        key = (y * @width) + x
        dark?(x, y) && !taken.key?(key) && !content?(x, y)
      end

      return true if blocking.empty?

      components(blocking).all? do |bounds, _pixels|
        width = bounds[2] - bounds[0]
        height = bounds[3] - bounds[1]
        !beyond_reach?(bounds) && ((width <= SPECK && height <= SPECK) || [width, height].min <= RULE)
      end
    end

    def inside?(boxes, x, y) = boxes.any? { |bx0, by0, bx1, by1| x >= bx0 && x < bx1 && y >= by0 && y < by1 }

    def ring(rect, near)
      x0, y0, x1, y1 = rect
      lx0, ly0, lx1, ly1 = @limit
      top = [y0 - near, ly0].max
      bottom = [y1 + near, ly1].min
      left = [x0 - near, lx0].max
      right = [x1 + near, lx1].min
      bands = [[left, top, right, y0], [left, y1, right, bottom], [left, y0, x0, y1], [x1, y0, right, y1]]
      bands.flat_map do |bx0, by0, bx1, by1|
        (by0...by1).flat_map { |y| (bx0...bx1).filter_map { |x| [x, y] if dark?(x, y) } }
      end
    end

    def edge_blob(rect)
      x0, y0, x1, y1 = rect
      seed = nil
      (x0...x1).each do |x|
        break if seed

        [y0, y1 - 1].each { |y| seed ||= [x, y] if dark?(x, y) && !content?(x, y) }
      end

      (y0...y1).each do |y|
        break if seed

        [x0, x1 - 1].each { |x| seed ||= [x, y] if dark?(x, y) && !content?(x, y) }
      end

      return nil unless seed

      lx0, ly0, lx1, ly1 = @limit
      start = (seed[1] * @width) + seed[0]
      seen = {start => true}
      stack = [start]
      pixels = [start]
      bounds = [seed[0], seed[1], seed[0] + 1, seed[1] + 1]
      until stack.empty?
        y, x = stack.pop.divmod(@width)
        bounds = union(bounds, [x, y, x + 1, y + 1])
        (-1..1).each do |dy|
          (-1..1).each do |dx|
            nx = x + dx
            ny = y + dy
            next if nx < lx0 || nx >= lx1 || ny < ly0 || ny >= ly1

            key = (ny * @width) + nx
            next if seen[key] || !dark?(nx, ny) || content?(nx, ny)

            seen[key] = true
            stack << key
            pixels << key
          end
        end
      end

      [bounds, pixels]
    end

    def any_dark?(x0, y0, x1, y1) = (y0...y1).any? { |y| (x0...x1).any? { |x| dark?(x, y) } }

    def edge_pixels(rect)
      x0, y0, x1, y1 = rect
      found = []
      (x0...x1).each do |x|
        found << [x, y0] if dark?(x, y0)
        found << [x, y1 - 1] if y1 - 1 > y0 && dark?(x, y1 - 1)
      end

      (y0...y1).each do |y|
        found << [x0, y] if dark?(x0, y)
        found << [x1 - 1, y] if x1 - 1 > x0 && dark?(x1 - 1, y)
      end

      found.uniq
    end

    def components(seeds)
      seen = {}
      lx0, ly0, lx1, ly1 = @limit
      seeds.filter_map do |sx, sy|
        start = (sy * @width) + sx
        next if seen[start]

        bounds = [sx, sy, sx + 1, sy + 1]
        pixels = [start]
        stack = [start]
        seen[start] = true
        until stack.empty?
          key = stack.pop
          y, x = key.divmod(@width)
          bounds[0] = x if x < bounds[0]
          bounds[1] = y if y < bounds[1]
          bounds[2] = x + 1 if x >= bounds[2]
          bounds[3] = y + 1 if y >= bounds[3]
          (-1..1).each do |dy|
            ny = y + dy
            next if ny < ly0 || ny >= ly1

            (-1..1).each do |dx|
              nx = x + dx
              next if nx < lx0 || nx >= lx1

              neighbor = (ny * @width) + nx
              next if seen[neighbor]
              next unless dark?(nx, ny) && !masked?(nx, ny)

              seen[neighbor] = true
              pixels << neighbor
              stack << neighbor
            end
          end
        end

        [bounds, pixels]
      end
    end

    def beyond_reach?(bounds)
      lx0, ly0, lx1, ly1 = @limit
      (bounds[0] <= lx0 && lx0.positive?) ||
        (bounds[1] <= ly0 && ly0.positive?) ||
        (bounds[2] >= lx1 && lx1 < @ink.width) ||
        (bounds[3] >= ly1 && ly1 < @ink.height)
    end

    def overlaps?(a, b) = a[0] < b[2] && b[0] < a[2] && a[1] < b[3] && b[1] < a[3]

    def union(a, b) = [[a[0], b[0]].min, [a[1], b[1]].min, [a[2], b[2]].max, [a[3], b[3]].max]
  end
end
