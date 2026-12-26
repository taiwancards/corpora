# frozen_string_literal: true

require_relative "lib/cyrillic"

module Retranscribe
  ROOT = Pathname(ENV.fetch("RETRANSCRIBE_ROOT") { Rails.root.to_s })
  HUAYU = ROOT.join("data/huayu")
  WRITE = ARGV.include?("--write")
  OUTPUT = ARGV.find { |arg| arg.start_with?("--output=") }&.delete_prefix("--output=")

  DATA_GLOBS = %w[data/huayu/**/*.{json,jsonl} data/textbook/**/*.json].freeze
  CODE_GLOBS = %w[
    config/locales/**/*.yml
    app/**/*.{rb,slim,js,svg,erb,html}
    lib/**/*.{rb,rake,js}
    site/**/*.{html,js}
    public/*.{html,js}
    spec/**/*.rb
  ]
    .freeze
  FOREIGN_KEYS = %w[en de vi ind id ja].freeze
  COURSE_FILES = %w[course_lessons.json course_cast.json course_countries.json].freeze
  ALLUSIVE_FILES = %w[chengyu.json].freeze
  KEPT_NICKNAMES = %w[莉莉].freeze
  KEPT_SPELLINGS = {"若珮" => "Жуо-пэй"}.freeze
  KEPT_PLACES = %w[小門嶼 小坵].freeze
  CODE_NAMES = %w[小華].freeze
  HAN = /\p{Han}/
  LETTER = "А-Яа-яЁё"
  NICKNAME_LEADS = %w[小 阿].freeze
  COMPOUND_SURNAMES = %w[歐陽 司馬 諸葛 上官 張簡 張廖 范姜].freeze

  SURNAME_READINGS = {
    "曾" => "zeng",
    "馮" => "feng",
    "解" => "xie",
    "單" => "shan",
    "繆" => "miao",
    "翟" => "zhai",
    "任" => "ren"
  }.freeze

  FAMOUS = %w[
    蔡英文
    賴清德
    馬英九
    陳水扁
    李登輝
    蔣介石
    蔣經國
    孫中山
    孫逸仙
    鄭成功
    柯文哲
    韓國瑜
    侯友宜
    朱立倫
    蘇貞昌
    陳建仁
    宋楚瑜
    連戰
    吳敦義
    王金平
    游錫堃
    林佳龍
    陳其邁
    黃國昌
    蕭美琴
    卓榮泰
    盧秀燕
    蔣萬安
    林飛帆
    王建民
    林書豪
    戴資穎
    周杰倫
    蔡依林
    鄧麗君
    李安
    侯孝賢
    楊德昌
    金城武
    林志玲
    張惠妹
    白先勇
    張愛玲
    胡適
    魯迅
    毛澤東
    習近平
    鄧小平
    孔子
    孟子
    老子
    莊子
    荀子
    墨子
    李白
    杜甫
    蘇軾
    蘇東坡
    王羲之
    秦始皇
    劉備
    曹操
    諸葛亮
    關羽
    岳飛
    包公
    包拯
    林默娘
    成龍
    李小龍
    黃仁勳
    張忠謀
    郭台銘
    唐鳳
    施振榮
    李遠哲
    丁肇中
    楊振寧
    李政道
    吳寶春
    江振誠
    林懷民
    吳念真
    魏德聖
    李國修
    陳之藩
    余光中
    席慕蓉
    龍應台
    林海音
    瓊瑤
    金庸
    三毛
    屈原
    白居易
    王維
    李清照
    陶淵明
    諸葛
    劉銘傳
    沈葆楨
    丘逢甲
    莫那魯道
    蔣渭水
    林獻堂
    賴和
    楊逵
    吳濁流
    李遠
    劉德華
    梁朝偉
    周星馳
    張學友
    王菲
    鄧紫棋
    林俊傑
    陶喆
    王力宏
    五月天
    阿妹
    江蕙
    費玉清
    張雨生
    羅大佑
    李宗盛
    陳綺貞
    陳昇
    伍佰
    吳青峰
    蕭敬騰
    楊丞琳
    郭婞淳
    林昀儒
    李智凱
    李洋
    王齊麟
    莊智淵
    曾雅妮
    盧彥勳
    謝淑薇
    詹詠然
    陳金鋒
    郭泓志
    曹錦輝
    陳偉殷
    王貞治
    楊岱鋼
    王柏融
    宋美齡
    陳誠
    嚴家淦
    謝長廷
    呂秀蓮
    蘇嘉全
    陳菊
    鄭文燦
    林全
    張善政
    江宜樺
    劉兆玄
    吳釗燮
    林鄭月娥
    李嘉誠
    李光耀
    李顯龍
    黃循財
    阿扁
    孫悟空
    豬八戒
    沙悟淨
    唐三藏
    華佗
    關公
    關聖
    宋江
    李娃
    鄭經
    鄭芝龍
    鄭克塽
    袁安
    媽祖
    朱天文
    朱天心
    錢穆
    張衡
    許仙
    鄭和
    秦檜
    曹寅
    曹雪芹
    王莽
    張角
    謝晉元
    蔡元培
    胡蘭成
    汪精衛
    蔣夢麟
    張恨水
    李叔同
    梁實秋
    湯唯
    張雨綺
    鄧超
    羅志祥
    余文樂
    楊千嬅
    吳宗憲
    桂綸鎂
    鈕承澤
    李康生
    陳湘琪
    畢飛宇
    鄧雨賢
    李世民
    史可法
    施耐庵
    王冕
    呂洞賓
    李鴻章
    李經方
    徐悲鴻
    王永慶
    馬端臨
    林黛玉
    賈寶玉
    賈母
    賈府
    薛寶釵
    薛蟠
    茅盾
    老舍
    巴金
    旺旺
    集集
    四四南村
    四四
    斯斯
    阿里巴巴
    阿里
    尋秦記
    呂布
    董卓
    辛棄疾
    周公
    莊周
    韓非
    孫子
    孫武
    范仲淹
    歐陽修
    王安石
    司馬遷
    司馬光
    朱熹
    王陽明
    鄭板橋
    林則徐
    許不了
    伍子胥
    吳子胥
    朱西甯
    朱宗慶
    鳳飛飛
    孔伋
    蕭道成
    劉裕
    孫山
    江文也
    呂泉生
    蕭泰然
    馬水龍
    許常惠
    李臨秋
    鄭麗文
    徐巧芯
    王世堅
    曾宇謙
    林昭亮
    許芳宜
    張大千
    張大春
    張曉風
    林文月
    林百里
    謝東閔
    余紀忠
    金士傑
    楊力州
    曾志朗
    彭婉如
    沈富雄
    張俊宏
    張燦鍙
    林本源
    花木蘭
    武則天
    周恩來
    林沖
    文天祥
    曾國藩
    曾季芬
    王作榮
    李安妮
    顏思齊
    馮京
    杜聰明
    戴萬生
    林朝英
    朱延平
    柳宗元
    康有為
    薛仁貴
    王熙鳳
    王皇后
    吳長慶
    吳長純
    徐熙媛
    徐熙娣
    洪一峰
    李泰祥
  ]
    .to_set
    .freeze
  MODERN = %w[詹益樺 邱福龍 李鎮源 黃玉郎 林俊德 盧嘉興 白嘉莉].freeze
  TITLES = %w[
    委員長
    理事長
    董事長
    執行長
    副市長
    副主委
    副總統
    委員
    主委
    召委
    部長
    次長
    議員
    議長
    立委
    市長
    縣長
    區長
    局長
    處長
    署長
    司長
    院長
    館長
    校長
    主任
    主席
    社長
    總統
    總裁
    里長
    導演
    同學
    女士
    老師
    醫師
    教授
    先生
    小姐
    太太
  ]
    .freeze
  HISTORICAL = /單縣|商朝|[西東]周|[南北]朝|北齊|殷商|楚河|[秦漢晉隋唐宋元明清][朝代]|帝|天皇|世祖|太祖|太宗|高宗|[東西]漢|[南北]宋|南唐|後周|[東西]晉|宋末|元初|明末|清初|清末|末年|洪武|年間|抗戰|金國|完顏|白娘子|千歲|王爺|大將公|民國初年|出家|法號|詞牌|填詞|詩人|丞相|宰相|大將|將軍|悍將|謀士|諸侯|刺史|知府|知縣|狀元|進士|科舉|咸陽|夏商|商周|[北東西]魏|西元\d{1,3}年|相傳|傳說|傳奇|神話|演義|西遊記|水滸|三國|春秋|戰國|匈奴|乾隆|康熙|雍正|嘉慶|道光|咸豐|同治|光緒|宣統|明治|大正|昭和|日治|清領|明鄭|鄭氏|鄭軍|延平|西元前|(?<!\d)1[0-8]\d\d年/
  CASE_ENDINGS = %w[ем ом а я у ю е].freeze
  NAME = /(?<![#{LETTER}-])[А-ЯЁ][а-яё]*(?:-[#{LETTER}]+)*(?![#{LETTER}-])/
  PREPOSITION = /(?<![#{LETTER}-])(?:[Сс]о|[Оо]бо?) /
  SURNAME_CUE = /(?<=фамилия |фамилии |фамилию |фамилией |фамилиях )/

  Change = Data.define(:zh, :old, :new, :evidence)

  class Engine
    attr_reader :changes, :readings, :surnames

    def initialize
      @changes = []
      @surnames = surname_table
      @readings = character_readings
      @lexemes = nil
      @common = common_words
      @places = place_names
      @blocked = blocked_words
    end

    def pair(zh, ru)
      return ru unless ru.is_a?(String) && zh.is_a?(String) && zh.match?(HAN) && ru.match?(/[А-ЯЁ]/)

      if zh.match?(HISTORICAL)
        modern = MODERN.select { |name| zh.include?(name) }
        return modern.reduce(ru) { |text, name| rename_full(name, text, 0, name[0]) }
      end

      return surname_gloss(zh, ru) if zh.length == 1

      shield(zh, ru) { |text| rename_people(zh, text) }
    end

    def rename_people(zh, ru)
      result = ru.dup
      famous = famous_spans(zh, FAMOUS)
      spans = surname_spans(zh).reject do |index, _surname|
        famous.any? { |span| span.cover?(index) }
      end

      spans.each { |index, surname| result = rename_full(zh, result, index, surname) }
      spans.each do |index, surname|
        result = rename_surname(zh, result, index, surname) unless blocked?(zh, index, surname.length)
      end

      nickname_spans(zh).each do |text|
        if KEPT_NICKNAMES.include?(text) ||
            [*famous, *famous_spans(zh, KEPT_PLACES)].any? { |span| span.cover?(zh.index(text)) } ||
            FAMOUS.include?(text) ||
            @common.include?(text) ||
            @places.include?(text)
          next
        end

        next if text[0] == text[1] && @lexemes.include?(text)

        result = rename_nickname(zh, result, text)
      end

      result
    end

    def restore(zh, ru)
      KEPT_PLACES.select { |name| zh.include?(name) }.each do |name|
        ru = restore_forms(zh, ru, name.delete_suffix("嶼").chars, "")
      end

      famous_people(zh).each do |name|
        surname, *given = name.chars
        ru = restore_forms(zh, ru, given, surname)
      end

      ru
    end

    def surname_gloss(zh, ru)
      return ru unless @surnames.key?(zh)

      syllables = @surnames.fetch(zh).split
      old = Cyrillic.word(syllables, system: Cyrillic::Palladius)
      new = Cyrillic.word(syllables, system: Cyrillic::Taiwan)
      return ru if old == new

      ru.gsub(/#{SURNAME_CUE.source}#{Regexp.escape(old)}(?![#{LETTER}])/) do |match|
        record(zh, match, new)
        new
      end
    end

    private

    def surname_table
      rows = JSON.parse(HUAYU.join("taiwan_names.json").read).fetch("surnames")
      table = rows
        .to_h { |row| [row["text"], Cyrillic.plain(row["pinyin"])] }
        .reject { |_, pinyin| pinyin.empty? }
        .merge(SURNAME_READINGS)
      COMPOUND_SURNAMES.each do |text|
        pinyin = Lexeme.find_by(text:)&.readings&.fetch("pinyin") || table.values_at(*text.chars).join(" ")
        table[text] = pinyin.split.map { |syllable| Cyrillic.plain(syllable) }.join(" ")
      end

      table
    end

    def character_readings
      Lexeme.where(kind: :character).pluck(:text, :readings, :data).to_h do |text, readings, data|
        listed = Array(data&.dig("readings")).map { |entry| entry.is_a?(Hash) ? entry["pinyin"] : entry }
        all = [readings["pinyin"], *listed].compact.flat_map { |pinyin| pinyin.to_s.split }
        [text, all.map { |pinyin| Cyrillic.plain(pinyin) }.select { |pinyin| Cyrillic.standard?(pinyin) }.uniq]
      end
    end

    def lexicon
      @lexicon ||= Lexeme
        .where(kind: %i[word collocation phrase])
        .where("char_length(text) BETWEEN 2 AND 4")
        .pluck(:text, Arel.sql("readings->>'pinyin'"))
    end

    def common_words = lexicon.filter_map { |text, pinyin| text if pinyin.to_s.match?(/\A\p{Ll}/) }.to_set

    def place_names
      places = JSON.parse(HUAYU.join("taiwan_places.json").read).flat_map { |row|
        [row["text"], row["text"].sub(/[區市縣鄉鎮村里]\z/, "")]
      }
      names = JSON.parse(HUAYU.join("segmentation_names.json").read).fetch("words")
      (places + names + Graded::Levels::NAMES).to_set
    end

    def blocked_words = lexicon_texts.dup.merge(@places)

    def lexicon_texts = @lexemes ||= lexicon.to_set(&:first)

    def blocked?(zh, index, length)
      return true if zh[index + length].to_s.match?(/[縣州]/)

      ((length + 1)..(length + 3)).any? { |size| index + size <= zh.length && @blocked.include?(zh[index, size]) }
    end

    def surname_spans(zh)
      spans = []
      index = 0
      while index < zh.length
        compound = COMPOUND_SURNAMES.find { |text| zh[index, 2] == text && @surnames.key?(text) }
        surname = compound || (@surnames.key?(zh[index]) ? zh[index] : nil)
        spans << [index, surname] if surname
        index += surname ? surname.length : 1
      end

      spans
    end

    def famous_people(zh)
      FAMOUS.select { |name|
        name.length == 3 && @surnames.key?(name[0]) && famous_spans(zh, [name]).any?
      }
    end

    def shield(zh, ru)
      kept = []
      famous_people(zh).each do |name|
        family, = surname_forms(name[0])
        combos(name[1..].chars).each do |given|
          full = /#{declined(family).source}\s+#{declined(Cyrillic.word(given, system: Cyrillic::Palladius)).source}/
          ru = ru.gsub(full) { |match| "\u{E000}#{kept.push(match).size - 1}\u{E001}" }
        end
      end

      yield(ru).gsub(/\u{E000}(\d+)\u{E001}/) { kept[::Regexp.last_match(1).to_i] }
    end

    def famous_spans(zh, names)
      names.flat_map do |name|
        next [] unless zh.include?(name[1..]) && zh.include?(name[0])

        pattern = /#{name[0]}(?:#{TITLES.join("|")})?#{name[1..]}/
        zh.enum_for(:scan, pattern).map { Regexp.last_match.begin(0)...Regexp.last_match.end(0) }
      end
    end

    def restore_forms(zh, ru, chars, surname)
      systems = [Cyrillic::FormerTaiwan, Cyrillic::Taiwan, Cyrillic::Palladius]
      combos(chars).each do |syllables|
        kept = Cyrillic.word(syllables, system: Cyrillic::Palladius)
        systems.map { |system| Cyrillic.word(syllables, system:, hyphen: true) }.uniq.each do |given|
          ru = swap_declined(zh, ru, given, kept)
        end

        next if surname.empty?

        established, = surname_forms(surname)
        systems.map { |system| Cyrillic.word(@surnames.fetch(surname).split, system:) }.uniq.each do |family|
          ru = ru.gsub(/#{declined(family).source}(?=\s+#{declined(kept).source})/) do |match|
            redecline(match, family, established).tap { |renamed| record(zh, match, renamed) }
          end
        end
      end

      ru
    end

    def nickname_spans(zh)
      zh
        .chars
        .each_cons(2)
        .with_index
        .filter_map do |(first, second), index|
          next unless first.match?(HAN) && second.match?(HAN)
          next unless first == second || NICKNAME_LEADS.include?(first)
          if (3..4).any? { |size| @lexemes.include?(zh[index, size]) } ||
              zh[index + 2].to_s.match?(/[路街巷橋島嶼]/)
            next
          end

          "#{first}#{second}"
        end
        .uniq
    end

    def surname_forms(surname)
      syllables = @surnames.fetch(surname).split
      [Cyrillic.word(syllables, system: Cyrillic::Palladius), Cyrillic.word(syllables, system: Cyrillic::Taiwan)]
    end

    def rename_full(zh, ru, index, surname)
      old_surname, new_surname = surname_forms(surname)

      given_options(zh, index + surname.length).each do |given|
        new_given = Cyrillic.word(given, system: Cyrillic::Taiwan, hyphen: given.size > 1)
        [old_surname, new_surname].uniq.product(palladius_forms(given)).each do |family, old_given|
          ru = ru.gsub(/#{declined(family).source}\s+#{declined(old_given).source}/) do |match|
            family_part, given_part = match.split(/\s+/, 2)
            renamed = "#{redecline(family_part, family, new_surname)} #{redecline(given_part, old_given, new_given)}"
            record(zh, match, renamed)
            renamed
          end
        end
      end

      ru
    end

    def rename_surname(zh, ru, index, surname)
      old_surname, new_surname = surname_forms(surname)
      if index.positive? && zh[index - 1] == "小"
        pattern = /(?<![#{LETTER}-])Сяо[\s-]#{declined(old_surname).source.delete_prefix("(?<![#{LETTER}-])")}/
        ru = ru.gsub(pattern) do |match|
          renamed = "Сяо-#{redecline(match.sub(/\AСяо[\s-]/, ""), old_surname, new_surname).downcase}"
          record(zh, match, renamed)
          renamed
        end
      end

      swap_declined(zh, ru, old_surname, new_surname)
    end

    def rename_nickname(zh, ru, text)
      combos(text.chars).each do |syllables|
        new = Cyrillic.word(syllables, system: Cyrillic::Taiwan, hyphen: true)
        palladius_forms(syllables).each { |old| ru = swap_declined(zh, ru, old, new) }
      end

      ru
    end

    def given_options(zh, start)
      title = TITLES.find { |candidate| zh[start, candidate.length] == candidate }
      starts = [start, title && (start + title.length)].compact
      starts.flat_map { |position| names_at(zh, position) }
    end

    def names_at(zh, start)
      [2, 1].flat_map do |size|
        chars = zh[start, size].to_s.chars
        next [] unless chars.size == size && chars.all? { |char| char.match?(HAN) }

        combos(chars)
      end
    end

    def combos(chars)
      lists = chars.map { |char| Array(@readings[char]).first(4) }
      return [] if lists.any?(&:empty?)

      lists.first.product(*lists.drop(1))
    end

    def palladius_forms(syllables)
      joined = Cyrillic.word(syllables, system: Cyrillic::Palladius)
      return [joined] if syllables.size == 1

      parts = syllables.map { |syllable| Cyrillic::Palladius.syllable(syllable) }
      [
        joined,
        joined.gsub(/н(?=[еёиюя])/, "нъ"),
        "#{parts.first.capitalize}-#{parts.drop(1).join("-")}",
        parts.map(&:capitalize).join("-")
      ].uniq
    end

    def declined(base)
      stem, endings = stem_and_endings(base)
      alternatives = endings.map { |ending| Regexp.escape(stem + ending) }
      /(?<![#{LETTER}-])(?:#{[Regexp.escape(base), *alternatives].join("|")})(?![#{LETTER}]|-[#{LETTER}])/
    end

    def stem_and_endings(base)
      case base[-1]
      when "ь", "й"
        [base[0..-2], %w[я ю ем ём е]]
      when /[аеёиоуыэюя]/i
        [base, []]
      else
        [base, %w[а у ом е]]
      end
    end

    def redecline(word, old_base, new_base)
      return new_base if word == old_base

      old_stem, = stem_and_endings(old_base)
      ending = word.delete_prefix(old_stem)
      grammatical_case = case ending
      when "я", "а"
        :genitive
      when "ю", "у"
        :dative
      when "ем", "ём", "ом"
        :instrumental
      else
        :prepositional
      end

      decline(new_base, grammatical_case)
    end

    def decline(base, grammatical_case)
      return base if base.match?(/[аеёиоуыэюя]\z/i)

      soft = base.end_with?("й", "ь")
      stem = soft ? base[0..-2] : base
      ending = {
        genitive: soft ? "я" : "а",
        dative: soft ? "ю" : "у",
        instrumental: soft ? "ем" : "ом",
        prepositional: "е"
      }.fetch(grammatical_case)
      stem + ending
    end

    def swap_declined(zh, text, old, new)
      return text if old == new

      text.gsub(declined(old)) do |match|
        renamed = redecline(match, old, new)
        record(zh, match, renamed)
        renamed
      end
    end

    def record(zh, old, new)
      @changes << Change.new(zh:, old:, new:, evidence: "older transcription") unless old == new
    end
  end

  class Speller
    Part = Data.define(:base, :ending)

    def initialize(readings, system, longest:)
      @readings = readings
      @longest = longest
      @table = readings.values.flatten.uniq.each_with_object({}) do |pinyin, table|
        system.spellings(pinyin).each { |text| table[text] ||= Cyrillic::Taiwan.syllable(pinyin) }
      end

      @spelled = Hash.new do |cache, char|
        cache[char] = @readings.fetch(char, []).flat_map { |pinyin| system.spellings(pinyin) }.to_set
      end
    end

    def parse(token)
      *heads, last = token.downcase.delete("ъ").split("-")
      leading = heads.map { |head| segment(head) }
      tail = CASE_ENDINGS
        .filter_map { |ending|
          next unless last.end_with?(ending)

          base = last.delete_suffix(ending)
          stem = if %w[а у ом е].include?(ending) && base.match?(/[бвгджзклмнпрстфхцчшщ]\z/)
            segment(
              base
            )
          end
          stem ||= segment("#{base}й") if %w[я ю ем е].include?(ending)
          stem ||= segment("#{base}ь") if %w[я ю ем е].include?(ending)
          [stem, ending] if stem
        }
        .first
      whole = segment(last)
      trailing, ending = whole ? [whole, ""] : tail
      return nil if trailing.nil? || leading.any?(&:nil?)

      Part.new(base: [*leading, trailing], ending:)
    end

    def segment(text, limit = @longest)
      return [text] if @table.key?(text)
      return nil if limit == 1

      (1...text.length).each do |size|
        head = text[0, size]
        next unless @table.key?(head)

        rest = segment(text[size..], limit - 1)
        return [head, *rest] if rest
      end

      nil
    end

    def respelled(syllable) = @table.fetch(syllable)

    def evidence(syllables, zh)
      zh.scan(/\p{Han}+/).each do |run|
        (0..(run.length - syllables.size)).each do |start|
          window = run[start, syllables.size]
          return window if window.chars.zip(syllables).all? { |char, syllable| @spelled[char].include?(syllable) }
        end
      end

      nil
    end
  end

  class Revision
    attr_reader :unconfirmed

    def initialize(engine)
      @engine = engine
      @former = Speller.new(engine.readings, Cyrillic::FormerTaiwan, longest: 1)
      @palladius = Speller.new(engine.readings, Cyrillic::Palladius, longest: 3)
      @unconfirmed = []
    end

    def apply(text, contexts)
      changes = []
      revised = text.gsub(/(#{PREPOSITION})?(#{NAME})/o) do |match|
        preposition = ::Regexp.last_match(1).to_s
        token = ::Regexp.last_match(2)
        renamed = respell(token)
        next match if renamed.nil? || renamed == token

        window = confirm(@former, token, contexts)
        if window.nil?
          @unconfirmed << [token, renamed]
          next match
        end

        next match if KEPT_SPELLINGS[window] == token

        changes << Change.new(zh: window, old: token, new: renamed, evidence: "former transcription")
        "#{settle(preposition, token, renamed)}#{renamed}"
      end

      [revised, changes]
    end

    def leftovers(text, contexts)
      text.scan(NAME).filter_map do |token|
        parsed = @palladius.parse(token)
        next if parsed.nil?

        syllables = parsed.base.flatten
        fresh = syllables.map { |syllable| @palladius.respelled(syllable) }.join
        next if fresh == syllables.join || !token.match?(/[ьй]|цз|чж|юа|ц|сю/i)

        window = confirm(@palladius, token, contexts)
        [token, window] if window
      end
    end

    private

    def respell(token)
      parsed = @former.parse(token)
      return nil if parsed.nil?

      syllables = parsed.base.flatten
      fresh = syllables.map { |syllable| @former.respelled(syllable) }
      return nil if fresh == syllables

      fresh[-1] = fresh.last.delete_suffix("й") unless parsed.ending.empty?
      fresh[-1] += parsed.ending
      token.split("-").zip(fresh).map { |part, text| part.match?(/\A[А-ЯЁ]/) ? text.capitalize : text }.join("-")
    end

    def confirm(speller, token, contexts)
      syllables = speller.parse(token).base.flatten
      if syllables.one?
        surname = contexts
          .lazy
          .filter_map { |zh|
            speller.evidence(syllables, zh.gsub(/\p{Han}/) { |char| @engine.surnames.key?(char) ? char : "。" })
          }
          .first
        return surname if surname
      end

      contexts.lazy.filter_map { |zh| speller.evidence(syllables, zh) }.first
    end

    def settle(preposition, old, new)
      return preposition.sub("о", "") if preposition.match?(/\A[Сс]о /) && old.start_with?("Щ")
      return preposition.sub("б", "") if preposition.match?(/\A[Оо]б /) && new.start_with?("В")

      preposition
    end
  end

  class Document
    Entry = Data.define(:index, :path, :text, :trail)

    def initialize(file)
      @file = file
      @raw = ROOT.join(file).read
      @roots = if file.end_with?(".jsonl")
        @raw.each_line.reject { |line| line.strip.empty? }.map { |line|
          JSON.parse(line)
        }
      else
        [JSON.parse(@raw)]
      end
      @texts = {}.compare_by_identity
    end

    def entries
      return enum_for(:entries) unless block_given?

      @index = -1
      @roots.each_with_index do |root, line|
        walk(root, @roots.size > 1 ? [line + 1] : [], []) { |entry| yield(entry) }
      end
    end

    def contexts(trail)
      levels = trail.reverse.flat_map do |container, key, depth|
        named = key.to_s.match?(HAN) ? [key.to_s] : []
        next named if depth.zero? && @roots.size == 1
        next named if depth == 1 && container.is_a?(Array) && @roots.size == 1

        [*named, direct(container), deep(container)]
      end

      levels.reject(&:empty?).uniq
    end

    def write(replacements)
      index = -1
      updated = @raw.gsub(/"(?:[^"\\]|\\.)*"/) do |literal|
        index += 1
        old, new = replacements[index]
        next literal if old.nil?
        raise "#{@file}: literal #{index} does not match" unless JSON.generate(old) == literal

        JSON.generate(new)
      end

      ROOT.join(@file).write(updated)
    end

    private

    def walk(node, path, trail, &)
      case node
      when Hash
        node.each do |key, value|
          @index += 1
          walk(value, [*path, key], [*trail, [node, key, trail.size]], &)
        end

      when Array
        node.each_with_index { |value, position|
          walk(value, [*path, position], [*trail, [node, position, trail.size]], &)
        }
      when String
        @index += 1
        yield(Entry.new(index: @index, path: path.join("/"), text: node, trail:)) if node.match?(/[А-ЯЁ]/)
      end
    end

    def direct(container)
      return "" unless container.is_a?(Hash)

      container.filter_map { |key, value| value if value.is_a?(String) && chinese?(key, value) }.join("。")
    end

    def chinese?(key, value) = !FOREIGN_KEYS.include?(key) && value.match?(HAN) && !value.match?(/[А-Яа-яЁё]/)

    def deep(container)
      @texts[container] ||= case container
      when Hash
        container
          .filter_map { |key, value|
            next if FOREIGN_KEYS.include?(key)

            value.is_a?(String) ? (value if chinese?(key, value)) : deep(value)
          }
          .join("。")
      when Array
        container.filter_map { |value| value.is_a?(String) ? (value if chinese?("", value)) : deep(value) }.join("。")
      else
        ""
      end
    end
  end

  module_function

  def run
    engine = Engine.new
    revision = Revision.new(engine)
    cast = JSON
      .parse(HUAYU.join("course_cast.json").read)
      .fetch("speakers")
      .flat_map { |who, row| [who, *Array(row["names"]).map { |name| name["zh"] }] }
      .join("。")
    plan = []
    unconfirmed = []
    leftovers = []

    files(DATA_GLOBS).each do |file|
      next unless ROOT.join(file).read.match?(/[А-ЯЁ]/)

      document = Document.new(file)
      replacements = {}
      document.entries do |entry|
        next unless entry.text.match?(NAME)

        contexts = document.contexts(entry.trail)
        contexts << cast if COURSE_FILES.include?(File.basename(file))
        engine.changes.clear
        restored = engine.restore(contexts.first.to_s, entry.text)
        revised, changes = revision.apply(restored, contexts)
        revised = engine.pair(contexts.first, revised) unless ALLUSIVE_FILES.include?(File.basename(file))
        changes += engine.changes
        revision.unconfirmed.each { |old, new|
          unconfirmed << {file:, path: entry.path, zh: contexts.first, text: entry.text, old:, new:}
        }
        revision.unconfirmed.clear
        revision.leftovers(revised, contexts.first(2)).each do |old, zh|
          leftovers << {file:, path: entry.path, name_zh: zh, name: old, zh: contexts.first, text: entry.text}
        end

        next if revised == entry.text

        replacements[entry.index] = [entry.text, revised]
        plan <<
          {file:, path: entry.path, zh: contexts.first, old: entry.text, new: revised, names: changes.map(&:to_h).uniq}
      end

      document.write(replacements) if WRITE && replacements.any?
    end

    files(CODE_GLOBS).each do |file|
      lines = ROOT.join(file).read.lines
      changed = lines.each_with_index.filter_map do |line, number|
        next unless line.match?(NAME)

        revised, changes = revision.apply(line, CODE_NAMES)
        revision.unconfirmed.each { |old, new|
          unconfirmed << {file:, path: (number + 1).to_s, zh: nil, text: line.strip, old:, new:}
        }
        revision.unconfirmed.clear
        next if revised == line

        plan <<
          {
            file:,
            path: (number + 1).to_s,
            zh: changes.first.zh,
            old: line.strip,
            new: revised.strip,
            names: changes.map(&:to_h).uniq
          }
        lines[number] = revised
      end

      ROOT.join(file).write(lines.join) if WRITE && changed.any?
    end

    report(plan, unconfirmed, leftovers)
  end

  def files(globs)
    globs
      .flat_map { |glob| ROOT.glob(glob) }
      .uniq
      .map { |path| path.relative_path_from(ROOT).to_s }
      .sort
  end

  def report(plan, unconfirmed, leftovers)
    puts("strings: #{plan.size}, unconfirmed: #{unconfirmed.size}, leftovers: #{leftovers.size}")
    plan.group_by { |row| row[:file] }.each { |file, rows| puts("  #{file}: #{rows.size}") }
    return unless OUTPUT

    {plan:, unconfirmed:, leftovers:}.each do |name, rows|
      Pathname(OUTPUT).join("#{name}.json").write("#{JSON.pretty_generate(rows)}\n")
    end
  end
end

Retranscribe.run
