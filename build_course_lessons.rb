# frozen_string_literal: true

require "json"

ROOT = File.expand_path("..", __dir__)
PATH = File.join(ROOT, "data/huayu/course_lessons.json")

PREFERRED = {
  "一個人" => ["ㄧˊ ˙ㄍㄜ ㄖㄣˊ", "yí ge rén"],
  "一次" => ["ㄧˊ ㄘˋ", "yí cì"],
  "一般人" => ["ㄧˋ ㄅㄢ ㄖㄣˊ", "yìbānrén"],
  "一週" => ["ㄧˋ ㄓㄡ", "yì zhōu"],
  "一開始" => ["ㄧ ㄎㄞ ㄕˇ", "yī kāishǐ"],
  "一點都不" => ["ㄧˋ ㄉㄧㄢˇ ㄉㄡ ㄅㄨˋ", "yìdiǎn dōu bù"],
  "三杯雞" => ["ㄙㄢ ㄅㄟ ㄐㄧ", "sānbēijī"],
  "上車" => ["ㄕㄤˋ ㄔㄜ", "shàngchē"],
  "下一站" => ["ㄒㄧㄚˋ ㄧˊ ㄓㄢˋ", "xià yí zhàn"],
  "下個" => ["ㄒㄧㄚˋ ˙ㄍㄜ", "xià ge"],
  "不一定" => ["ㄅㄨˋ ㄧˊ ㄉㄧㄥˋ", "bù yídìng"],
  "不太" => ["ㄅㄨˊ ㄊㄞˋ", "bú tài"],
  "不知道" => ["ㄅㄨˋ ㄓ ㄉㄠˋ", "bù zhīdào"],
  "丟下去" => ["ㄉㄧㄡ ㄒㄧㄚˋ ㄑㄩˋ", "diū xiàqù"],
  "並不是" => ["ㄅㄧㄥˋ ㄅㄨˊ ㄕˋ", "bìng bú shì"],
  "中南部" => ["ㄓㄨㄥ ㄋㄢˊ ㄅㄨˋ", "zhōngnánbù"],
  "也是" => ["ㄧㄝˇ ㄕˋ", "yěshì"],
  "了" => ["˙ㄌㄜ", "le"],
  "交通規則" => ["ㄐㄧㄠ ㄊㄨㄥ ㄍㄨㄟ ㄗㄜˊ", "jiāotōng guīzé"],
  "人資" => ["ㄖㄣˊ ㄗ", "rénzī"],
  "什麼時候" => ["ㄕㄣˊ ˙ㄇㄜ ㄕˊ ㄏㄡˋ", "shénme shíhòu"],
  "代工" => ["ㄉㄞˋ ㄍㄨㄥ", "dàigōng"],
  "你好" => ["ㄋㄧˇ ㄏㄠˇ", "nǐ hǎo"],
  "俄文" => ["ㄜˊ ㄨㄣˊ", "éwén"],
  "俄語" => ["ㄜˊ ㄩˇ", "éyǔ"],
  "保價" => ["ㄅㄠˇ ㄐㄧㄚˋ", "bǎojià"],
  "保費" => ["ㄅㄠˇ ㄈㄟˋ", "bǎofèi"],
  "保險費" => ["ㄅㄠˇ ㄒㄧㄢˇ ㄈㄟˋ", "bǎoxiǎnfèi"],
  "個" => ["˙ㄍㄜ", "ge"],
  "倒垃圾" => ["ㄉㄠˋ ㄌㄜˋ ㄙㄜˋ", "dào lèsè"],
  "借過" => ["ㄐㄧㄝˋ ㄍㄨㄛˋ", "jièguò"],
  "假訊息" => ["ㄐㄧㄚˇ ㄒㄩㄣˋ ㄒㄧˊ", "jiǎ xùnxí"],
  "做不到" => ["ㄗㄨㄛˋ ㄅㄨˊ ㄉㄠˋ", "zuò bú dào"],
  "做好" => ["ㄗㄨㄛˋ ㄏㄠˇ", "zuòhǎo"],
  "停機" => ["ㄊㄧㄥˊ ㄐㄧ", "tíngjī"],
  "健保費" => ["ㄐㄧㄢˋ ㄅㄠˇ ㄈㄟˋ", "jiànbǎofèi"],
  "免洗餐具" => ["ㄇㄧㄢˇ ㄒㄧˇ ㄘㄢ ㄐㄩˋ", "miǎnxǐ cānjù"],
  "免運" => ["ㄇㄧㄢˇ ㄩㄣˋ", "miǎnyùn"],
  "兩個字" => ["ㄌㄧㄤˇ ˙ㄍㄜ ㄗˋ", "liǎng ge zì"],
  "六折" => ["ㄌㄧㄡˋ ㄓㄜˊ", "liùzhé"],
  "再看" => ["ㄗㄞˋ ㄎㄢˋ", "zài kàn"],
  "再過" => ["ㄗㄞˋ ㄍㄨㄛˋ", "zài guò"],
  "初五" => ["ㄔㄨ ㄨˇ", "chūwǔ"],
  "刻印店" => ["ㄎㄜˋ ㄧㄣˋ ㄉㄧㄢˋ", "kèyìndiàn"],
  "前幾名" => ["ㄑㄧㄢˊ ㄐㄧˇ ㄇㄧㄥˊ", "qián jǐ míng"],
  "剩下的" => ["ㄕㄥˋ ㄒㄧㄚˋ ˙ㄉㄜ", "shèng xià de"],
  "加起來" => ["ㄐㄧㄚ ㄑㄧˇ ㄌㄞˊ", "jiā qǐlái"],
  "勞動人口" => ["ㄌㄠˊ ㄉㄨㄥˋ ㄖㄣˊ ㄎㄡˇ", "láodòng rénkǒu"],
  "勞工局" => ["ㄌㄠˊ ㄍㄨㄥ ㄐㄩˊ", "láogōngjú"],
  "南島語系" => ["ㄋㄢˊ ㄉㄠˇ ㄩˇ ㄒㄧˋ", "nándǎo yǔxì"],
  "取件" => ["ㄑㄩˇ ㄐㄧㄢˋ", "qǔjiàn"],
  "另一" => ["ㄌㄧㄥˋ ㄧ", "lìng yī"],
  "另一回事" => ["ㄌㄧㄥˋ ㄧˋ ㄏㄨㄟˊ ㄕˋ", "lìng yì huí shì"],
  "另一方面" => ["ㄌㄧㄥˋ ㄧˋ ㄈㄤ ㄇㄧㄢˋ", "lìng yì fāngmiàn"],
  "台啤" => ["ㄊㄞˊ ㄆㄧˊ", "táipí"],
  "右手邊" => ["ㄧㄡˋ ㄕㄡˇ ㄅㄧㄢ", "yòushǒubiān"],
  "吃不下" => ["ㄔ ㄅㄨˊ ㄒㄧㄚˋ", "chī bú xià"],
  "吃飽" => ["ㄔ ㄅㄠˇ", "chībǎo"],
  "吊照" => ["ㄉㄧㄠˋ ㄓㄠˋ", "diàozhào"],
  "吧" => ["˙ㄅㄚ", "ba"],
  "呢" => ["˙ㄋㄜ", "ne"],
  "和" => ["ㄏㄢˋ", "hàn"],
  "哪個" => ["ㄋㄚˇ ˙ㄍㄜ", "nǎ ge"],
  "哪裡都" => ["ㄋㄚˇ ㄌㄧˇ ㄉㄡ", "nǎlǐ dōu"],
  "啊" => ["˙ㄚ", "a"],
  "問法" => ["ㄨㄣˋ ㄈㄚˇ", "wènfǎ"],
  "喝" => ["ㄏㄜ", "hē"],
  "嗎" => ["˙ㄇㄚ", "ma"],
  "回收率" => ["ㄏㄨㄟˊ ㄕㄡ ㄌㄩˋ", "huíshōulǜ"],
  "國家語言" => ["ㄍㄨㄛˊ ㄐㄧㄚ ㄩˇ ㄧㄢˊ", "guójiā yǔyán"],
  "圖書證" => ["ㄊㄨˊ ㄕㄨ ㄓㄥˋ", "túshūzhèng"],
  "在職證明" => ["ㄗㄞˋ ㄓˊ ㄓㄥˋ ㄇㄧㄥˊ", "zàizhí zhèngmíng"],
  "基本工資" => ["ㄐㄧ ㄅㄣˇ ㄍㄨㄥ ㄗ", "jīběn gōngzī"],
  "外國人" => ["ㄨㄞˋ ㄍㄨㄛˊ ㄖㄣˊ", "wàiguórén"],
  "大夜班" => ["ㄉㄚˋ ㄧㄝˋ ㄅㄢ", "dàyèbān"],
  "大小章" => ["ㄉㄚˋ ㄒㄧㄠˇ ㄓㄤ", "dàxiǎozhāng"],
  "大法官" => ["ㄉㄚˋ ㄈㄚˇ ㄍㄨㄢ", "dàfǎguān"],
  "天公" => ["ㄊㄧㄢ ㄍㄨㄥ", "tiāngōng"],
  "太好了" => ["ㄊㄞˋ ㄏㄠˇ ˙ㄌㄜ", "tài hǎo le"],
  "好吧" => ["ㄏㄠˇ ˙ㄅㄚ", "hǎo ba"],
  "好幾" => ["ㄏㄠˇ ㄐㄧˇ", "hǎojǐ"],
  "好懂" => ["ㄏㄠˇ ㄉㄨㄥˇ", "hǎodǒng"],
  "好認" => ["ㄏㄠˇ ㄖㄣˋ", "hǎorèn"],
  "它們" => ["ㄊㄚ ˙ㄇㄣ", "tāmen"],
  "專用袋" => ["ㄓㄨㄢ ㄩㄥˋ ㄉㄞˋ", "zhuānyòngdài"],
  "小病" => ["ㄒㄧㄠˇ ㄅㄧㄥˋ", "xiǎobìng"],
  "少不了" => ["ㄕㄠˇ ㄅㄨˋ ㄌㄧㄠˇ", "shǎobùliǎo"],
  "居住者" => ["ㄐㄩ ㄓㄨˋ ㄓㄜˇ", "jūzhùzhě"],
  "居家服務" => ["ㄐㄩ ㄐㄧㄚ ㄈㄨˊ ㄨˋ", "jūjiā fúwù"],
  "工作天" => ["ㄍㄨㄥ ㄗㄨㄛˋ ㄊㄧㄢ", "gōngzuòtiān"],
  "工具機" => ["ㄍㄨㄥ ㄐㄩˋ ㄐㄧ", "gōngjùjī"],
  "左手邊" => ["ㄗㄨㄛˇ ㄕㄡˇ ㄅㄧㄢ", "zuǒshǒubiān"],
  "已讀不回" => ["ㄧˇ ㄉㄨˊ ㄅㄨˋ ㄏㄨㄟˊ", "yǐdú bù huí"],
  "市中心" => ["ㄕˋ ㄓㄨㄥ ㄒㄧㄣ", "shìzhōngxīn"],
  "常備藥" => ["ㄔㄤˊ ㄅㄟˋ ㄧㄠˋ", "chángbèiyào"],
  "年輕" => ["ㄋㄧㄢˊ ㄑㄧㄥ", "niánqīng"],
  "幾個" => ["ㄐㄧˇ ˙ㄍㄜ", "jǐ ge"],
  "待轉區" => ["ㄉㄞˋ ㄓㄨㄢˇ ㄑㄩ", "dàizhuǎnqū"],
  "很多" => ["ㄏㄣˇ ㄉㄨㄛ", "hěn duō"],
  "很少" => ["ㄏㄣˇ ㄕㄠˇ", "hěn shǎo"],
  "復振" => ["ㄈㄨˋ ㄓㄣˋ", "fùzhèn"],
  "怎麼說" => ["ㄗㄣˇ ˙ㄇㄜ ㄕㄨㄛ", "zěnme shuō"],
  "愈來愈" => ["ㄩˋ ㄌㄞˊ ㄩˋ", "yù lái yù"],
  "戶籍地" => ["ㄏㄨˋ ㄐㄧˊ ㄉㄧˋ", "hùjídì"],
  "手續費" => ["ㄕㄡˇ ㄒㄩˋ ㄈㄟˋ", "shǒuxùfèi"],
  "承辦人" => ["ㄔㄥˊ ㄅㄢˋ ㄖㄣˊ", "chéngbànrén"],
  "投票率" => ["ㄊㄡˊ ㄆㄧㄠˋ ㄌㄩˋ", "tóupiàolǜ"],
  "折現" => ["ㄓㄜˊ ㄒㄧㄢˋ", "zhéxiàn"],
  "插座" => ["ㄔㄚ ㄗㄨㄛˋ", "chāzuò"],
  "換車" => ["ㄏㄨㄢˋ ㄔㄜ", "huànchē"],
  "撐不下去" => ["ㄔㄥ ㄅㄨˊ ㄒㄧㄚˋ ㄑㄩˋ", "chēng bú xiàqù"],
  "收下" => ["ㄕㄡ ㄒㄧㄚˋ", "shōuxià"],
  "新年快樂" => ["ㄒㄧㄣ ㄋㄧㄢˊ ㄎㄨㄞˋ ㄌㄜˋ", "xīnnián kuàilè"],
  "新聞台" => ["ㄒㄧㄣ ㄨㄣˊ ㄊㄞˊ", "xīnwéntái"],
  "易碎" => ["ㄧˋ ㄙㄨㄟˋ", "yìsuì"],
  "最低" => ["ㄗㄨㄟˋ ㄉㄧ", "zuìdī"],
  "最遠" => ["ㄗㄨㄟˋ ㄩㄢˇ", "zuì yuǎn"],
  "會考" => ["ㄏㄨㄟˋ ㄎㄠˇ", "huìkǎo"],
  "有一天" => ["ㄧㄡˇ ㄧˋ ㄊㄧㄢ", "yǒu yì tiān"],
  "核退" => ["ㄏㄜˊ ㄊㄨㄟˋ", "hétuì"],
  "梅花肉" => ["ㄇㄟˊ ㄏㄨㄚ ㄖㄡˋ", "méihuāròu"],
  "橘色" => ["ㄐㄩˊ ㄙㄜˋ", "júsè"],
  "歡迎光臨" => ["ㄏㄨㄢ ㄧㄥˊ ㄍㄨㄤ ㄌㄧㄣˊ", "huānyíng guānglín"],
  "每年" => ["ㄇㄟˇ ㄋㄧㄢˊ", "měinián"],
  "氣象署" => ["ㄑㄧˋ ㄒㄧㄤˋ ㄕㄨˇ", "qìxiàngshǔ"],
  "水煮" => ["ㄕㄨㄟˇ ㄓㄨˇ", "shuǐzhǔ"],
  "永久居留" => ["ㄩㄥˇ ㄐㄧㄡˇ ㄐㄩ ㄌㄧㄡˊ", "yǒngjiǔ jūliú"],
  "沒問題" => ["ㄇㄟˊ ㄨㄣˋ ㄊㄧˊ", "méi wèntí"],
  "減碳" => ["ㄐㄧㄢˇ ㄊㄢˋ", "jiǎntàn"],
  "炒" => ["ㄔㄠˇ", "chǎo"],
  "無骨" => ["ㄨˊ ㄍㄨˇ", "wúgǔ"],
  "燃煤" => ["ㄖㄢˊ ㄇㄟˊ", "ránméi"],
  "特休" => ["ㄊㄜˋ ㄒㄧㄡ", "tèxiū"],
  "狗牌" => ["ㄍㄡˇ ㄆㄞˊ", "gǒupái"],
  "獨有" => ["ㄉㄨˊ ㄧㄡˇ", "dúyǒu"],
  "甘蔗汁" => ["ㄍㄢ ㄓㄜˋ ㄓ", "gānzhèzhī"],
  "用電量" => ["ㄩㄥˋ ㄉㄧㄢˋ ㄌㄧㄤˋ", "yòngdiànliàng"],
  "留下來" => ["ㄌㄧㄡˊ ㄒㄧㄚˋ ㄌㄞˊ", "liú xiàlái"],
  "留言區" => ["ㄌㄧㄡˊ ㄧㄢˊ ㄑㄩ", "liúyánqū"],
  "登入" => ["ㄉㄥ ㄖㄨˋ", "dēngrù"],
  "白班" => ["ㄅㄞˊ ㄅㄢ", "báibān"],
  "百分之" => ["ㄅㄞˇ ㄈㄣ ㄓ", "bǎifēnzhī"],
  "的" => ["˙ㄉㄜ", "de"],
  "的時候" => ["˙ㄉㄜ ㄕˊ ㄏㄡˋ", "de shíhòu"],
  "的話" => ["˙ㄉㄜ ㄏㄨㄚˋ", "de huà"],
  "直走" => ["ㄓˊ ㄗㄡˇ", "zhízǒu"],
  "直選" => ["ㄓˊ ㄒㄩㄢˇ", "zhíxuǎn"],
  "石化業" => ["ㄕˊ ㄏㄨㄚˋ ㄧㄝˋ", "shíhuàyè"],
  "矽盾" => ["ㄒㄧˋ ㄉㄨㄣˋ", "xìdùn"],
  "碎玻璃" => ["ㄙㄨㄟˋ ㄅㄛ ㄌㄧˊ", "suì bōlí"],
  "稅率" => ["ㄕㄨㄟˋ ㄌㄩˋ", "shuìlǜ"],
  "稱為" => ["ㄔㄥ ㄨㄟˊ", "chēngwéi"],
  "第二" => ["ㄉㄧˋ ㄦˋ", "dì'èr"],
  "等一下" => ["ㄉㄥˇ ㄧˊ ㄒㄧㄚˋ", "děng yí xià"],
  "紅線" => ["ㄏㄨㄥˊ ㄒㄧㄢˋ", "hóngxiàn"],
  "紙本" => ["ㄓˇ ㄅㄣˇ", "zhǐběn"],
  "累進" => ["ㄌㄟˇ ㄐㄧㄣˋ", "lěijìn"],
  "綁約" => ["ㄅㄤˇ ㄩㄝ", "bǎngyuē"],
  "網購" => ["ㄨㄤˇ ㄍㄡˋ", "wǎnggòu"],
  "網路媒體" => ["ㄨㄤˇ ㄌㄨˋ ㄇㄟˊ ㄊㄧˇ", "wǎnglù méitǐ"],
  "網銀" => ["ㄨㄤˇ ㄧㄣˊ", "wǎngyín"],
  "續借" => ["ㄒㄩˋ ㄐㄧㄝˋ", "xùjiè"],
  "罰錢" => ["ㄈㄚˊ ㄑㄧㄢˊ", "fáqián"],
  "群組" => ["ㄑㄩㄣˊ ㄗㄨˇ", "qúnzǔ"],
  "羽球" => ["ㄩˇ ㄑㄧㄡˊ", "yǔqiú"],
  "聽不懂" => ["ㄊㄧㄥ ㄅㄨˋ ㄉㄨㄥˇ", "tīng bù dǒng"],
  "聽得懂" => ["ㄊㄧㄥ ˙ㄉㄜ ㄉㄨㄥˇ", "tīng de dǒng"],
  "育嬰假" => ["ㄩˋ ㄧㄥ ㄐㄧㄚˋ", "yùyīngjià"],
  "自備杯" => ["ㄗˋ ㄅㄟˋ ㄅㄟ", "zìbèibēi"],
  "薪水單" => ["ㄒㄧㄣ ㄕㄨㄟˇ ㄉㄢ", "xīnshuǐdān"],
  "行動電源" => ["ㄒㄧㄥˊ ㄉㄨㄥˋ ㄉㄧㄢˋ ㄩㄢˊ", "xíngdòng diànyuán"],
  "行員" => ["ㄏㄤˊ ㄩㄢˊ", "hángyuán"],
  "行車紀錄器" => ["ㄒㄧㄥˊ ㄔㄜ ㄐㄧˋ ㄌㄨˋ ㄑㄧˋ", "xíngchē jìlùqì"],
  "試衣間" => ["ㄕˋ ㄧ ㄐㄧㄢ", "shìyījiān"],
  "話雖如此" => ["ㄏㄨㄚˋ ㄙㄨㄟ ㄖㄨˊ ㄘˇ", "huà suī rúcǐ"],
  "語系" => ["ㄩˇ ㄒㄧˋ", "yǔxì"],
  "語言學家" => ["ㄩˇ ㄧㄢˊ ㄒㄩㄝˊ ㄐㄧㄚ", "yǔyánxuéjiā"],
  "說實話" => ["ㄕㄨㄛ ㄕˊ ㄏㄨㄚˋ", "shuō shíhuà"],
  "誰" => ["ㄕㄟˊ", "shéi"],
  "調高" => ["ㄊㄧㄠˊ ㄍㄠ", "tiáogāo"],
  "豆乳雞" => ["ㄉㄡˋ ㄖㄨˇ ㄐㄧ", "dòurǔjī"],
  "買得起" => ["ㄇㄞˇ ˙ㄉㄜ ㄑㄧˇ", "mǎi de qǐ"],
  "買菜" => ["ㄇㄞˇ ㄘㄞˋ", "mǎicài"],
  "資訊工程" => ["ㄗ ㄒㄩㄣˋ ㄍㄨㄥ ㄔㄥˊ", "zīxùn gōngchéng"],
  "跟得上" => ["ㄍㄣ ˙ㄉㄜ ㄕㄤˋ", "gēn de shàng"],
  "跟著" => ["ㄍㄣ ˙ㄓㄜ", "gēn zhe"],
  "路考" => ["ㄌㄨˋ ㄎㄠˇ", "lùkǎo"],
  "轉診單" => ["ㄓㄨㄢˇ ㄓㄣˇ ㄉㄢ", "zhuǎnzhěndān"],
  "追不上" => ["ㄓㄨㄟ ㄅㄨˊ ㄕㄤˋ", "zhuī bú shàng"],
  "送餐" => ["ㄙㄨㄥˋ ㄘㄢ", "sòngcān"],
  "這一代" => ["ㄓㄜˋ ㄧˊ ㄉㄞˋ", "zhè yí dài"],
  "這件事" => ["ㄓㄜˋ ㄐㄧㄢˋ ㄕˋ", "zhè jiàn shì"],
  "這幾年" => ["ㄓㄜˋ ㄐㄧˇ ㄋㄧㄢˊ", "zhè jǐ nián"],
  "這點" => ["ㄓㄜˋ ㄉㄧㄢˇ", "zhè diǎn"],
  "連假" => ["ㄌㄧㄢˊ ㄐㄧㄚˋ", "liánjià"],
  "運動中心" => ["ㄩㄣˋ ㄉㄨㄥˋ ㄓㄨㄥ ㄒㄧㄣ", "yùndòng zhōngxīn"],
  "違憲" => ["ㄨㄟˊ ㄒㄧㄢˋ", "wéixiàn"],
  "還沒" => ["ㄏㄞˊ ㄇㄟˊ", "hái méi"],
  "那種" => ["ㄋㄚˋ ㄓㄨㄥˇ", "nà zhǒng"],
  "那邊" => ["ㄋㄚˋ ㄅㄧㄢ", "nàbiān"],
  "郵務員" => ["ㄧㄡˊ ㄨˋ ㄩㄢˊ", "yóuwùyuán"],
  "鄭氏" => ["ㄓㄥˋ ㄕˋ", "Zhèngshì"],
  "酒駕" => ["ㄐㄧㄡˇ ㄐㄧㄚˋ", "jiǔjià"],
  "醫療費" => ["ㄧ ㄌㄧㄠˊ ㄈㄟˋ", "yīliáofèi"],
  "鐵鋁罐" => ["ㄊㄧㄝˇ ㄌㄩˇ ㄍㄨㄢˋ", "tiělǚguàn"],
  "鑑賞期" => ["ㄐㄧㄢˋ ㄕㄤˇ ㄑㄧˊ", "jiànshǎngqí"],
  "長照" => ["ㄔㄤˊ ㄓㄠˋ", "chángzhào"],
  "長達" => ["ㄔㄤˊ ㄉㄚˊ", "chángdá"],
  "門號" => ["ㄇㄣˊ ㄏㄠˋ", "ménhào"],
  "限塑" => ["ㄒㄧㄢˋ ㄙㄨˋ", "xiànsù"],
  "除役" => ["ㄔㄨˊ ㄧˋ", "chúyì"],
  "陸上警報" => ["ㄌㄨˋ ㄕㄤˋ ㄐㄧㄥˇ ㄅㄠˋ", "lùshàng jǐngbào"],
  "雞肉" => ["ㄐㄧ ㄖㄡˋ", "jīròu"],
  "離岸風電" => ["ㄌㄧˊ ㄢˋ ㄈㄥ ㄉㄧㄢˋ", "lí'àn fēngdiàn"],
  "預付卡" => ["ㄩˋ ㄈㄨˋ ㄎㄚˇ", "yùfùkǎ"],
  "頭期款" => ["ㄊㄡˊ ㄑㄧˊ ㄎㄨㄢˇ", "tóuqíkuǎn"],
  "飛走" => ["ㄈㄟ ㄗㄡˇ", "fēizǒu"],
  "飯前" => ["ㄈㄢˋ ㄑㄧㄢˊ", "fànqián"],
  "飯後" => ["ㄈㄢˋ ㄏㄡˋ", "fànhòu"],
  "飲用水" => ["ㄧㄣˇ ㄩㄥˋ ㄕㄨㄟˇ", "yǐnyòngshuǐ"],
  "館員" => ["ㄍㄨㄢˇ ㄩㄢˊ", "guǎnyuán"],
  "首購" => ["ㄕㄡˇ ㄍㄡˋ", "shǒugòu"]
}.freeze

data = JSON.parse(File.read(PATH))
lessons = data.fetch("lessons", []).sort_by { |lesson| lesson["number"] }
stages = data.fetch("stages", []).sort_by { |stage| stage["order"].to_i }
grammar = JSON.parse(File.read(File.join(ROOT, "data/huayu/grammar_lessons.json"))).to_h { |row| [row["slug"], row] }

texts = lessons.flat_map { |lesson| Array(lesson["vocabulary"]).map { |word| word["zh"] } }.uniq
pairs = lessons.flat_map { |lesson| Array(lesson["vocabulary"]).map { |word| word.values_at("zh", "pos") } }
entries = Huayu::CourseLessons.lexemes_for(pairs)

unread = []
unlinked = []
unknown_grammar = []

lessons.each do |lesson|
  Array(lesson["vocabulary"]).each do |word|
    lexeme = entries[[word["zh"], Huayu::CourseLessons.measure?(word["pos"])]]
    reading = PREFERRED[word["zh"]] ||
      (lexeme && lexeme.readings["zhuyin"].present? && lexeme.readings.values_at("zhuyin", "pinyin"))
    word["zhuyin"], word["pinyin"] = reading if reading
    unread << "#{lesson["slug"]}: #{word["zh"]}" if word["zhuyin"].blank?
    unlinked << "#{lesson["slug"]}: #{word["zh"]}" if lexeme.nil?
  end

  slugs = Array(lesson["grammar"]).map { |ref| ref["slug"] } +
    lesson.dig("text", "lines").to_a.flat_map { |line| Array(line["grammar"]) } +
    Array(lesson["tasks"]).filter_map { |task| task["grammar"].presence }
  slugs.uniq.each { |slug| unknown_grammar << "#{lesson["slug"]}: #{slug}" unless grammar.key?(slug) }
end

analyzer = Huayu::TextAnalyzer.new(locale: :en)
builder = Huayu::CourseTasks.new(lessons, segment: -> (text) { analyzer.segment(text) })

lessons.each { |lesson| lesson["exercises"] = builder.exercises(lesson, Random.new(lesson["number"] * 7919 + 13)) }

stages.each do |stage|
  own = lessons.select { |lesson| lesson["stage"] == stage["slug"] }
  stage["exam"] = own.empty? ? [] : builder.exam(stage, own)
end

File.write(PATH, JSON.pretty_generate(data.merge("stages" => stages, "lessons" => lessons)))

short = lessons.select { |lesson| lesson["exercises"].size < Huayu::CourseTasks::TARGET }
unused = PREFERRED.keys - texts
spoken = lessons.flat_map { |lesson| lesson.dig("text", "lines").to_a.map { |line| line["zh"] } }.join("\n")
absent = unused.reject { |word| spoken.include?(word) }

def listed(title, rows)
  puts("#{title}: #{rows.size}")
  rows.each { |row| puts("  #{row}") }
end

puts(
  "lessons #{lessons.size}, tasks #{lessons.sum { |lesson| lesson["exercises"].size }}, exams #{stages.sum { |stage| stage["exam"].size }}"
)
listed("words without a reading", unread)
listed("grammar slugs that do not exist", unknown_grammar.uniq)
listed(
  "lessons with fewer than #{Huayu::CourseTasks::TARGET} exercises",
  short.map { |lesson| "#{lesson["number"]} #{lesson["slug"]}: #{lesson["exercises"].size}" }
)
listed("tasks of an unknown kind", builder.unknown_kinds.uniq)
listed("authored tasks that could not be built", builder.problems.uniq)
listed("vocabulary words with no lexeme to link to", unlinked)
puts("preferred readings not in any vocabulary list: #{unused.size}, of them absent from every line: #{absent.size}")
