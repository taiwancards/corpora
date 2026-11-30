# frozen_string_literal: true

require "open3"

require_relative "document"

module Tocfl
  module Cover
    PASSES = [["cover", "150", nil], ["cover-psm6", "150", "6"], ["cover-300-psm6", "300", "6"]].freeze

    module_function

    def minutes(document)
      PASSES.each do |name, resolution, mode|
        found = scan(read(document, name, resolution, mode))
        return found if found
      end

      nil
    end

    def scan(text)
      found = text.scan(/(\d{2,3})\s*minutes/i).flatten + text.scan(/(\d{2,3})\s*分\s*鐘/).flatten
      found.map(&:to_i).find { |value| value.between?(10, 180) }
    end

    def read(document, name, resolution, mode)
      file = File.join(document.cache_dir, "#{name}.txt")
      unless File.exist?(file)
        image = File.join(document.cache_dir, name)
        Open3.capture3(
          "pdftoppm",
          "-r",
          resolution,
          "-gray",
          "-png",
          "-f",
          "1",
          "-l",
          "1",
          "-singlefile",
          document.path,
          image
        )
        options = mode ? ["--psm", mode] : []
        text, _err, status = Open3.capture3("tesseract", "#{image}.png", "-", "-l", "chi_tra+eng", *options)
        File.write(file, status.success? ? text : "")
      end

      File.read(file)
    end
  end
end
