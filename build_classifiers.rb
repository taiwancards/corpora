#!/usr/bin/env ruby
# frozen_string_literal: true

require "csv"
require "roo"

require_relative "lib/corpus"

NUMERALS = "一二三四五六七八九十兩百千萬幾半這那每"
NUM_RUN = /[#{NUMERALS}]+/
LIANGCI = /量詞|計算[^。]{0,30}的單位/
POS_TAG = /\[(名|動|形|副|代|助|介|連|歎|嘆|擬|量|綴)\]/
EXAMPLE = /\[例\]([^⏎\n]*)/
COUNTER_PREFIX = "#{NUMERALS}大小多幾整".chars.to_set
BOUNDARY = "的了是在和與或就都也而但卻很沒不會要能可又還請將被把給對從跟為以之"
  .chars
  .to_set
HAN_RANGE = ("\u{3400}".."\u{9FFF}")

MAX_WORD = 6
MIN_CORPUS = 3
NOUN_CATEGORIES = %w[individual collective container partition temporary].to_set

NOT_A_NOUN = %w[
  一些
  一樣
  一點
  上
  上下
  下
  中
  之
  之一
  之中
  之內
  之前
  之外
  之後
  之間
  人家
  什麼
  他
  他們
  以上
  以下
  以來
  以內
  以前
  以外
  以後
  你
  你們
  來
  內
  其中
  別人
  前
  前後
  可以
  同時
  外
  多少
  大家
  她
  她們
  妳
  它
  它們
  左右
  後
  我
  我們
  是
  時候
  時間
  會
  有
  期間
  本身
  止
  沒
  沒有
  為止
  當中
  當時
  者
  能
  自己
  裡
  要
  誰
  起
  開始
]
  .to_set

CURATED = [
  %w[位 攝影師],
  %w[名 攝影師],
  %w[臺 洗碗機],
  %w[臺 烘手機],
  %w[瓶 清潔劑],
  %w[個 吸管杯],
  %w[個 咖啡杯],
  %w[幅 水彩畫],
  %w[張 水彩畫],
  %w[塊 防滑墊],
  %w[家 進口商],
  %w[朵 茉莉花],
  %w[瓶 碳酸飲料],
  %w[杯 烏龍奶茶],
  %w[位 堂哥],
  %w[個 堂哥],
  %w[顆 丸子],
  %w[齣 舞臺劇],
  %w[部 舞臺劇],
  %w[根 柺杖],
  %w[支 柺杖],
  %w[片 痴心],
  %w[個 路痴],
  %w[座 炮臺],
  %w[番 脣舌],
  %w[則 惡耗],
  %w[個 惡耗],
  %w[段 千古佳話],
  %w[座 車站],
  %w[個 兒子],
  %w[罐 胡椒粉],
  %w[包 胡椒粉],
  %w[包 甜辣醬],
  %w[包 專用垃圾袋],
  %w[瓶 甜辣醬],
  %w[個 專用垃圾袋],
  %w[個 寶特瓶],
  %w[個 領班],
  %w[個 作業員],
  %w[個 機台],
  %w[支 寶特瓶],
  %w[張 通知單],
  %w[張 薪資單],
  %w[張 班表],
  %w[張 門卡],
  %w[位 設計師],
  %w[位 領班],
  %w[位 作業員],
  %w[名 設計師],
  %w[名 作業員],
  %w[份 薪資單],
  %w[份 班表],
  %w[份 勞動契約],
  %w[筆 膳宿費],
  %w[筆 住宿費],
  %w[筆 伙食費],
  %w[筆 全勤獎金],
  %w[段 休息時間],
  %w[條 生產線],
  %w[條 警戒線],
  %w[臺 機台],
  %w[雙 安全鞋],
  %w[副 護目鏡],
  %w[件 職災],
  %w[起 職災],
  %w[次 健康檢查],
  %w[道 警戒線],
  %w[個 避難包],
  %w[個 後背包],
  %w[個 逃生包],
  %w[個 急救包],
  %w[個 夾鏈袋],
  %w[個 哨子],
  %w[個 外出籠],
  %w[個 手提包],
  %w[個 助聽器],
  %w[個 開罐器],
  %w[個 電子鎖],
  %w[個 掉落物],
  %w[個 救濟站],
  %w[個 配售站],
  %w[個 假帳號],
  %w[個 防空避難所],
  %w[個 掩體],
  %w[個 暖暖包],
  %w[個 瓦斯罐],
  %w[個 法式濾壓壺],
  %w[個 摩卡壺],
  %w[個 虹吸壺],
  %w[包 濕紙巾],
  %w[包 調理包],
  %w[包 口糧],
  %w[包 紙尿褲],
  %w[片 紙尿褲],
  %w[片 護墊],
  %w[片 貼布],
  %w[片 碘片],
  %w[顆 乾電池],
  %w[顆 碘片],
  %w[支 哨子],
  %w[支 棉花棒],
  %w[根 棉花棒],
  %w[條 牽繩],
  %w[條 繃帶],
  %w[條 止血帶],
  %w[條 充電線],
  %w[條 逃生路線],
  %w[條 海底電纜],
  %w[條 營養棒],
  %w[條 棕線],
  %w[把 瑞士刀],
  %w[瓶 優碘],
  %w[瓶 豆奶],
  %w[盞 手提燈],
  %w[盞 警示燈],
  %w[臺 AED],
  %w[臺 卡式爐],
  %w[臺 咖啡機],
  %w[臺 義式咖啡機],
  %w[臺 手搖發電機],
  %w[副 擔架],
  %w[副 助聽器],
  %w[雙 工作手套],
  %w[張 避難地圖],
  %w[張 召集令],
  %w[份 避難地圖],
  %w[份 離線地圖],
  %w[份 營養午餐],
  %w[份 待用餐],
  %w[扇 逃生門],
  %w[座 逃生梯],
  %w[陣 巨響],
  %w[陣 濃煙],
  %w[聲 巨響],
  %w[股 濃煙],
  %w[位 傷患],
  %w[位 傷者],
  %w[位 照護者],
  %w[位 救護人員],
  %w[位 緊急聯絡人],
  %w[位 防災士],
  %w[名 傷患],
  %w[名 傷者],
  %w[名 救護人員],
  %w[名 防災士],
  %w[名 可疑人物],
  %w[起 危安事件],
  %w[起 隨機攻擊],
  %w[起 核子事故],
  %w[起 恐怖攻擊],
  %w[則 假消息],
  %w[則 假資訊],
  %w[場 造勢大會],
  %w[場 災變],
  %w[杯 義式濃縮],
  %w[杯 那堤],
  %w[杯 馥列白],
  %w[杯 馥芮白],
  %w[杯 冷萃咖啡],
  %w[隻 小鳥],
  %w[張 抵用券],
  %w[張 聯單],
  %w[間 駕訓班],
  %w[家 駕訓班],
  %w[本 特刊],
  %w[筆 獎勵金],
  %w[堂 線上課程],
  %w[門 線上課程],
  %w[組 組合包],
  %w[個 組合包],
  %w[隻 毛孩],
  %w[個 毛孩],
  %w[個 國中生],
  %w[位 國中生],
  %w[名 國中生],
  %w[個 補給站]
].to_set.freeze

EXCLUDE = [
  %w[行 博物館],
  %w[行 遺址],
  %w[行 臉],
  %w[重 站],
  %w[重 方向],
  %w[股 國小],
  %w[股 地區],
  %w[股 方向],
  %w[層 遺址],
  %w[層 塔],
  %w[邊 可能],
  %w[邊 說明],
  %w[邊 回答],
  %w[邊 目前],
  %w[邊 站],
  %w[家 大小],
  %w[家 燈火],
  %w[家 站],
  %w[家 龍],
  %w[個 站],
  %w[個 女],
  %w[個 男],
  %w[個 表],
  %w[個 基本],
  %w[個 比較],
  %w[個 現在],
  %w[個 臺灣],
  %w[個 台灣],
  %w[個 目前],
  %w[種 女生],
  %w[種 地方],
  %w[種 專業],
  %w[張 站],
  %w[張 臺灣],
  %w[位 努力],
  %w[位 數],
  %w[位 許],
  %w[條 情形],
  %w[座 典型],
  %w[艘 補助],
  %w[部 外匯],
  %w[堆 中國],
  %w[堆 台灣],
  %w[堆 南部],
  %w[堆 國中],
  %w[堆 妹],
  %w[堵 站],
  %w[劑 才能],
  %w[格 公園],
  %w[格 路],
  %w[所 網球],
  %w[邊 現在],
  %w[邊 過去],
  %w[個 明天],
  %w[個 便宜],
  %w[種 便宜],
  %w[個 最後],
  %w[個 裡面],
  %w[位 目前],
  %w[個 安全],
  %w[個 臨時],
  %w[個 必要],
  %w[個 書面],
  %w[個 外在],
  %w[個 國],
  %w[個 紅色],
  %w[件 紅色],
  %w[個 藍色],
  %w[個 綠色],
  %w[個 歐洲],
  %w[個 日本],
  %w[個 美國],
  %w[個 國際],
  %w[個 億],
  %w[份 一帶],
  %w[個 活],
  %w[種 活],
  %w[個 健康],
  %w[個 英文],
  %w[句 英文],
  %w[個 成效],
  %w[支 結],
  %w[種 錯],
  %w[個 愛],
  %w[種 愛],
  %w[個 火],
  %w[個 空],
  %w[個 被],
  %w[個 民主],
  %w[個 政治],
  %w[個 正義],
  %w[種 比較],
  %w[種 基本],
  %w[種 大小],
  %w[個 鐘],
  %w[股 腦],
  %w[重 市],
  %w[對 臺灣],
  %w[對 兒子],
  %w[本 木]
].to_set

def han_only?(word) = word.each_char.all? { |char| HAN_RANGE.cover?(char) }

def clean(text) = text.to_s.gsub("_x000D_", "\n").tr("\r", "\n")

def read_xlsx(path)
  return to_enum(:read_xlsx, path) unless block_given?
  return unless path.exist?

  sheet = Roo::Excelx.new(path.to_s)
  sheet.default_sheet = sheet.sheets.first
  header = sheet.row(1)
  index = %w[字詞名 釋義 注音一式 漢語拼音].to_h { |name| [name, header.index(name)] }

  (2..sheet.last_row).each do |number|
    row = sheet.row(number)
    word = row[index["字詞名"]]
    gloss = row[index["釋義"]]
    next if word.nil? || gloss.nil?

    yield word.to_s, clean(gloss), row[index["注音一式"]], row[index["漢語拼音"]]
  end
end

def tocfl_forms(row)
  raw = row["Variants"].to_s
  unless Corpus.strip(raw).empty?
    begin
      parsed = JSON.parse(raw)
      forms = parsed.filter_map { |entry| Corpus.strip(entry["Traditional"].to_s).presence }
      return forms
    rescue JSON::ParserError
      nil
    end
  end

  row["Traditional"].to_s.split(%r{[/／]}).filter_map { |form| Corpus.strip(form).presence }
end

def parts_of_speech
  tocfl = {}
  CSV.foreach(Corpus.data("huayu/tocfl.csv"), headers: true, encoding: "bom|utf-8") do |row|
    tocfl_forms(row).each { |form| tocfl[form] = row["POS"].to_s }
  end

  moe = {}
  read_xlsx(Corpus.corpora("moedict/dict_revised.xlsx")) do |word, gloss, _, _|
    tags = gloss.scan(POS_TAG).flatten
    (moe[word] ||= Set.new).merge(tags) if tags.any?
  end

  [tocfl, moe.transform_values(&:sort)]
end

def classifier_entries
  entries = {}
  read_xlsx(Corpus.corpora("moedict/dict_concised.xlsx")) do |word, gloss, zhuyin, pinyin|
    next if word.length > 2 || !gloss.match?(LIANGCI)

    start = gloss.index("量詞")
    tail = (start ? gloss[start..] : gloss).split(/\n[[:space:]]*[[:digit:]]+\./).first.to_s
    entries[word] = {"zhuyin" => zhuyin, "pinyin" => pinyin, "gloss" => Corpus.strip(tail)}
  end

  entries
end

def dictionary_words
  words = Set.new
  words.merge(Corpus.read_json(Corpus.corpora("concised.json")).map { |entry| entry["word"] })
  words.merge(Corpus.read_json(Corpus.data("huayu/school_levels.json")).map { |row| row["traditional"] })
  CSV.foreach(Corpus.data("huayu/tocfl.csv"), headers: true, encoding: "bom|utf-8") { |row|
    words.merge(tocfl_forms(row))
  }
  words.select { |word| word && !word.empty? && han_only?(word) }.to_set
end

def moe_pairs(entries, words)
  found = Set.new
  entries.each do |classifier, entry|
    entry["gloss"].scan(EXAMPLE).flatten.each do |example|
      example.split(/[、，,　]/).each do |raw|
        item = Corpus.strip(raw)
        next unless item.include?(classifier)

        head, _, noun = item.partition(classifier)
        next if head.empty? || !head.chars.all? { |char| COUNTER_PREFIX.include?(char) }

        trimmed = noun.gsub(/\A[。」「.]+|[。」「.]+\z/, "")
        found << [classifier, trimmed] if words.include?(trimmed)
      end
    end
  end

  found
end

def cedict_pairs(words)
  path = Corpus.app_root.join("dict_and_corpora/dictionaries/cedict.json")
  return {} unless path.exist?

  found = {}
  Corpus.read_json(path).each do |headword, entry|
    next unless words.include?(headword)

    Array(entry["glosses"]).each do |gloss|
      next unless gloss.start_with?("CL:")

      gloss[3..].split(",").each_with_index do |item, position|
        classifier = Corpus.strip(item.split("|").first.to_s.gsub(/\[.*?\]/, ""))
        found[[classifier, headword]] ||= position unless classifier.empty?
      end
    end
  end

  found
end

def corpus_pairs(classifiers, words, noun_test)
  counts = Hash.new(0)
  loose = Hash.new(0)
  usage = Hash.new(0)
  sentences = 0

  longest = -> (chars, start) do
    [MAX_WORD, chars.length - start].min.downto(1) do |length|
      token = chars[start, length].join
      return token if words.include?(token)
    end

    nil
  end

  Corpus.data("corpora/sentences").glob("*.json").sort.each do |path|
    Corpus.read_json(path).each do |sentence|
      sentences += 1
      chars = sentence.chars

      offset = 0
      while (match = NUM_RUN.match(sentence, offset))
        start = match.begin(0)
        after = match.end(0)
        offset = after
        next if start.positive? && "第進退".include?(chars[start - 1])
        next if after >= chars.length

        [2, 1].each do |size|
          classifier = chars[after, size]&.join
          next if classifier.nil? || !classifiers.include?(classifier)

          covering = longest.call(chars, after)
          break if covering && covering.length > size
          break if words.include?(chars[start...(after + size)].join)

          usage[classifier] += 1
          noun = longest.call(chars, after + size)
          if noun && !classifiers.include?(noun) && noun_test.call(noun)
            loose[[classifier, noun]] += 1
            stop = after + size + noun.length
            tail = stop < chars.length ? chars[stop] : ""
            counts[[classifier, noun]] += 1 if tail.empty? || !HAN_RANGE.cover?(tail) || BOUNDARY.include?(tail)
          end

          break
        end
      end
    end
  end

  [counts, loose, usage, sentences]
end

tocfl, moe_pos = parts_of_speech
tocfl_nouns = tocfl.filter_map { |word, pos| word if pos.to_s.split("/").include?("N") }.to_set
moe_nouns = moe_pos.filter_map { |word, tags| word if tags.include?("名") }.to_set

curated_nouns = CURATED.to_set(&:last)

noun_test = -> (word) do
  return true if curated_nouns.include?(word)
  return false if NOT_A_NOUN.include?(word) || word.match?(/\A#{NUM_RUN}\z/o)
  return tocfl_nouns.include?(word) if word.length == 1

  tocfl_nouns.include?(word) || moe_nouns.include?(word)
end

entries = classifier_entries
words = dictionary_words
classifiers = entries.keys.to_set

from_moe = moe_pairs(entries, words)
from_cedict = cedict_pairs(words).select { |(classifier, _), _| classifiers.include?(classifier) }
from_corpus, loose, usage, sentences = corpus_pairs(classifiers, words, noun_test)

pairs = {}
(from_moe | from_cedict.keys.to_set | from_corpus.keys.to_set | CURATED).each do |pair|
  classifier, noun = pair
  next if NOT_A_NOUN.include?(noun)

  sources = []
  sources << "moe" if from_moe.include?(pair)
  sources << "cedict" if from_cedict.key?(pair)
  sources << "corpus" if from_corpus.key?(pair)
  sources << "curated" if CURATED.include?(pair)

  (pairs[classifier] ||= []) <<
    {
      "noun" => noun,
      "count" => from_corpus.fetch(pair, 0),
      "seen" => loose.fetch(pair, 0),
      "rank" => from_cedict[pair],
      "sources" => sources
    }
end

pairs.each_value { |rows| rows.sort_by! { |row| [-row["seen"], -row["count"], row["noun"]] } }

payload = {
  "classifiers" => entries.sort.to_h { |word, entry|
    [
      word,
      {
        "zhuyin" => entry["zhuyin"],
        "pinyin" => entry["pinyin"],
        "gloss" => entry["gloss"],
        "tocfl" => tocfl[word],
        "usage" => usage.fetch(word, 0)
      }
    ]
  },
  "pairs" => pairs
}

Corpus.write_json(Corpus.app_root.join("dict_and_corpora/classifier_candidates.json"), payload)

ours = Corpus.read_json(Corpus.data("huayu/measure_words.json")).to_h { |row| [row["traditional"], row["category"]] }

kept = ours.sort.to_h do |classifier, category|
  allowed = NOUN_CATEGORIES.include?(category)
  chosen = pairs.fetch(classifier, []).select { |row|
    !EXCLUDE.include?([classifier, row["noun"]]) &&
      (%w[moe cedict curated].intersect?(row["sources"]) || (allowed && row["count"] >= MIN_CORPUS))
  }
  [classifier, {"usage" => usage.fetch(classifier, 0), "nouns" => chosen}]
end

Corpus.write_json(Corpus.data("huayu/classifier_pairs.json"), kept, pretty: true)

speech = {}
tocfl.each { |word, pos| (speech[word] ||= {})["tocfl"] = pos }
moe_pos.each { |word, tags| (speech[word] ||= {})["moe"] = tags }
speech = speech.sort.to_h.select { |word, _| word && !word.empty? && han_only?(word) }

Corpus.write_json(Corpus.data("huayu/parts_of_speech.json"), speech, pretty: true)

total = pairs.each_value.sum(&:length)
Corpus.report("sentences scanned", total: sentences)
Corpus.report("classifiers in 簡編本", total: entries.size)
Corpus.report("candidate pairs", total: total, moe: from_moe.size, cedict: from_cedict.size, corpus: from_corpus.size)
Corpus.report(
  "selected",
  pairs: kept.each_value.sum { |row| row["nouns"].length },
  classifiers: kept.count { |_, row| row["nouns"].any? }
)
Corpus.report("parts of speech", tocfl: tocfl.size, moe: moe_pos.size)
