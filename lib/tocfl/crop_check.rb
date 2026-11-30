# frozen_string_literal: true

require_relative "cropper"
require_relative "document"
require_relative "rows"
require_relative "text"

module Tocfl
  class CropCheck
    Subject = Data.define(:image, :placed, :role, :own, :labels_allowed, :anchor)
    Finding = Data.define(:image, :reason)
    MARGIN = 40
    MIN_AREA = 12
    NOTICE = /全部結束|測驗結束|考試結束|This is the end/i

    def initialize(markers)
      @markers = markers
    end

    def run(subjects)
      ordered = subjects.sort_by { |subject| [subject.placed.document.path, subject.placed.page] }
      @neighbours = ordered.group_by { |subject| [subject.placed.document.path, subject.placed.page] }
      ordered.flat_map { |subject| inspect(subject) + near(subject) } + coverage(ordered)
    end

    RING = 5

    def near(subject)
      placed = subject.placed
      ink = placed.document.fine(placed.page)
      x, y, w, h = placed.pixels
      others = Array(@neighbours&.dig([placed.document.path, placed.page]))
        .reject { |other| other.equal?(subject) }
        .map { |other| other.placed.pixels }
      words = placed.document.words(placed.page).map do |token|
        [
          (token.x0 * Cropper::SCALE) - 3,
          (token.y0 * Cropper::SCALE) - 3,
          (token.x1 * Cropper::SCALE) + 3,
          (token.y1 * Cropper::SCALE) + 3
        ]
      end

      level = Document::FAINT_LEVEL
      edges = {
        "top" => [x, [y - RING, 0].max, x + w, y],
        "bottom" => [x, y + h, x + w, [y + h + RING, ink.height].min],
        "left" => [[x - RING, 0].max, y, x, y + h],
        "right" => [x + w, y, [x + w + RING, ink.width].min, y + h]
      }
      edges.filter_map do |edge, (x0, y0, x1, y1)|
        hit = (y0...y1).any? do |row|
          (x0...x1).any? do |column|
            ink.bytes.getbyte((row * ink.width) + column) < level &&
              others.none? { |ox, oy, ow, oh| column >= ox && column < ox + ow && row >= oy && row < oy + oh } &&
              words.none? { |wx0, wy0, wx1, wy1| column >= wx0 && column < wx1 && row >= wy0 && row < wy1 }
          end
        end

        Finding.new(image: subject.image, reason: "ink just outside the #{edge} border") if hit
      end
    end

    def coverage(subjects)
      pages = subjects
        .select { |subject| %i[stem option context intro].include?(subject.role) }
        .group_by { |subject| [subject.placed.document, subject.placed.page] }
      pages.flat_map do |(document, page), list|
        rects = subjects
          .select { |subject| subject.placed.document.equal?(document) && subject.placed.page == page }
          .map { |subject| frame_of(subject.placed) }
        text = list.all? { |subject| subject.role == :intro }
        uncovered(document, page, rects, text: text).map do |piece|
          Finding.new(image: "page #{page}", reason: "ink at #{piece.to_a.inspect} lies outside every picture")
        end
      end
    end

    def uncovered(document, page, rects, text: false)
      tokens = Rows.tokens(document.words(page))
      masks = text ? [] : tokens.map { |token|
        token.box.pad(token.text.match?(Text::LABEL_ONLY) || token.text.match?(Text::ANCHOR) ? 4 : 1.5)
      }
      box = document.page_box(page)
      hidden = masks + rects.map { |rect| rect.pad(1) }
      notices = tokens.select { |token| token.text.match?(NOTICE) }
      document
        .components(page, Box.new(0, MARGIN, box.width, box.height - MARGIN), masks: masks, merge: 6)
        .filter_map do |piece|
          next if piece.area < MIN_AREA || rects.any? { |rect| covers?(rect, piece) }
          next if notices.any? { |token| piece.contains_center?(token.box) }

          rest = document.ink_box(page, piece, masks: hidden)
          rest if rest && rest.width >= 2 && rest.height >= 2 && rest.area >= MIN_AREA
        end
    end

    def inspect(subject)
      found = []
      edges = touching_edges(subject.placed)
      found << Finding.new(image: subject.image, reason: "ink on the #{edges.join(", ")} border") if edges.any?
      foreign(subject).each do |token|
        found << Finding.new(image: subject.image, reason: "holds the neighbouring mark #{token.text}")
      end

      cut(subject).each do |token|
        found << Finding.new(image: subject.image, reason: "cuts the mark #{token.text}")
      end

      spanned(subject).each do |token|
        found << Finding.new(image: subject.image, reason: "reaches across question #{token.text}")
      end

      found
    end

    def self.edges(ink, pixels)
      x, y, w, h = pixels
      level = Document::FAINT_LEVEL
      dark = -> (column, row) { ink.bytes.getbyte((row * ink.width) + column) < level }
      crossing = lambda do |column, row, outer_column, outer_row|
        dark.call(column, row) &&
          (-1..1).any? do |shift|
            if outer_row == row
              candidate = row + shift
              candidate >= 0 && candidate < ink.height && dark.call(outer_column, candidate)
            else
              candidate = column + shift
              candidate >= 0 && candidate < ink.width && dark.call(candidate, outer_row)
            end
          end
      end

      found = []
      found << "top" if y.positive? && (x...(x + w)).any? { |column| crossing.call(column, y, column, y - 1) }
      if y + h < ink.height && (x...(x + w)).any? { |column| crossing.call(column, y + h - 1, column, y + h) }
        found << "bottom"
      end

      found << "left" if x.positive? && (y...(y + h)).any? { |row| crossing.call(x, row, x - 1, row) }
      found << "right" if x + w < ink.width && (y...(y + h)).any? { |row| crossing.call(x + w - 1, row, x + w, row) }
      found
    end

    private

    def frame_of(placed)
      x, y, w, h = placed.pixels
      Box.new(x / Cropper::SCALE, y / Cropper::SCALE, (x + w) / Cropper::SCALE, (y + h) / Cropper::SCALE)
    end

    def covers?(rect, piece)
      outer = rect.pad(2)
      outer.x0 <= piece.x0 && outer.x1 >= piece.x1 && outer.y0 <= piece.y0 && outer.y1 >= piece.y1
    end

    def touching_edges(placed)
      self.class.edges(placed.document.fine(placed.page), placed.pixels)
    end

    def cut(subject)
      placed = subject.placed
      x, y, w, h = placed.pixels
      @markers.fetch(placed.document.path, []).select do |token|
        next false unless token.page == placed.page

        left = token.x0 * Cropper::SCALE
        right = token.x1 * Cropper::SCALE
        top = token.y0 * Cropper::SCALE
        bottom = token.y1 * Cropper::SCALE
        across = [right, x + w].min - [left, x].max
        down = [bottom, y + h].min - [top, y].max
        inside = left >= x - 1 && right <= x + w + 1 && top >= y - 1 && bottom <= y + h + 1
        across > 1 && down > 1 && !inside && inked?(placed, token)
      end
    end

    def inked?(placed, token)
      x, y, w, h = placed.pixels
      ink = placed.document.fine(placed.page)
      columns = ([token.x0 * Cropper::SCALE, x].max.ceil...[token.x1 * Cropper::SCALE, x + w].min.floor)
      rows = ([token.y0 * Cropper::SCALE, y].max.ceil...[token.y1 * Cropper::SCALE, y + h].min.floor)
      rows.any? { |row|
        columns.any? { |column| ink.bytes.getbyte((row * ink.width) + column) < Document::FAINT_LEVEL }
      }
    end

    def spanned(subject)
      anchor = subject.anchor
      return [] unless anchor && %i[stem option].include?(subject.role)

      placed = subject.placed
      _x, y, w, h = placed.pixels
      right = placed.pixels[0] + w
      @markers.fetch(placed.document.path, []).select do |token|
        next false unless token.page == placed.page && token.text.match?(Text::ANCHOR)
        next false if token == anchor || (token.y0 - anchor.y0).abs < 8 || subject.own.any? { |own| own == token }
        next false if token.text.to_i == anchor.text.to_i

        middle = token.box.center_y * Cropper::SCALE
        middle > y && middle < y + h && token.x1 * Cropper::SCALE < right
      end
    end

    def foreign(subject)
      return [] unless %i[stem option].include?(subject.role)

      placed = subject.placed
      x, y, w, h = placed.pixels
      @markers.fetch(placed.document.path, []).select do |token|
        next false unless token.page == placed.page
        next false if subject.own&.any? { |own| own.equal?(token) }
        next false if subject.labels_allowed && token.text.match?(Text::LABEL_ONLY)

        inked?(placed, token)
      end
    end
  end
end
