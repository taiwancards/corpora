# corpora

The offline data pipeline of [TaiwanCards](https://github.com/taiwancards/taiwancards),
an application for learning Taiwanese Mandarin. It collects Taiwanese texts,
splits them into sentences and words, and builds the frequency lists, segmentation
model, thesaurus and other data files the application reads. It also holds the
measurements behind those files.

The scripts run on a developer's machine when a corpus or a method changes.
Nothing here runs on the server.

- [SCRIPTS.md](SCRIPTS.md): what each script does and how to run it
- [METHOD.md](METHOD.md): the algorithms and their measurements

## Layout

| Path       | Contents                                                        |
| ---------- | --------------------------------------------------------------- |
| `*.rb`     | pipeline scripts, one task per file                             |
| `*.py`     | the thesaurus and two scripts that read exam papers             |
| `fetch.sh` | downloads the raw sources                                       |
| `lib/`     | shared code: paths, segmentation, filtering, spreadsheet reader |
| `rails/`   | scripts that move translations in and out of the database       |
| `test/`    | unit tests for `lib/`                                           |

## Run the tests

You need Ruby and one gem, [twfilter](https://github.com/taiwan-corpora/twfilter).
Rails, a database and corpus files are not needed.

```bash
gem install twfilter
rake test
```

The fixtures are written by hand and contain no corpus material.

## Run the pipeline

The repository lives in the `corpora/` directory of the application, and the
scripts run from the application root with its bundle:

```bash
bundle exec ruby corpora/build_vocabulary.rb
```

Raw sources are read from `dict_and_corpora/corpora/` and results are written to
`data/`, both in the application repository. No corpus text is included here, so a
script does nothing useful until you have your own copies of the sources.

Download addresses and keys come from `.env` in the application repository, which
is never committed; `.env.dev` lists the variables. No credential or download
endpoint is stored here. The one exception is the public Wikidata query service,
which `build_given_names.rb` calls when it has no saved copy.

| Variable               | Effect                                                                |
| ---------------------- | --------------------------------------------------------------------- |
| `CORPORA_DIR`          | where the raw sources are                                             |
| `DATA_DIR`             | where the shared library reads and writes application data            |
| `TWP_CORES`            | number of processes for scripts that use `Corpus.each_slice_parallel` |
| `TWC_WORKERS`          | number of processes for the bigram counters, 1 by default             |
| `FREQUENCY_PRODUCTION` | which sources `build_frequency.rb` counts, `native` by default        |

## Sources

Attribution and licenses. The links lead to home pages only.

`content_sources.json` in the application lists twenty-three sources. Eighteen are
natively composed in Taiwan, three are mechanically converted to Taiwan orthography
and two are translated from English. The last five are counted for comparison and
kept out of the reference model.

### Licenses permitting commercial use

| Source                                                                                                   | Register    | License                                     |
| -------------------------------------------------------------------------------------------------------- | ----------- | ------------------------------------------- |
| [全國法規資料庫](https://law.moj.gov.tw/) — Laws & Regulations Database                                  | official    | OGDL v1                                     |
| [教育部重編國語辭典修訂本](https://dict.revised.moe.edu.tw/) — MOE Revised Dictionary                    | academic    | CC BY-ND 3.0 TW                             |
| [教育部國語辭典簡編本](https://dict.concised.moe.edu.tw/) — MOE Concised Dictionary                      | academic    | CC BY-ND 3.0 TW                             |
| [教育部成語典](https://dict.idioms.moe.edu.tw/) — MOE Dictionary of Idioms                               | literary    | CC BY-ND 3.0 TW                             |
| [國家教育研究院 TBCL](https://coct.naer.edu.tw/page.jsp?ID=41) — NAER proficiency benchmark examples     | colloquial  | CC BY 4.0; NAER open government declaration |
| [樂詞網](https://terms.naer.edu.tw/) — NAER bilingual terminology, signage and counters                  | official    | NAER open government declaration            |
| [全國姓名統計分析](https://www.ris.gov.tw/) — Ministry of the Interior naming statistics                 | reference   | OGDL v1                                     |
| [全字庫 CNS 11643](https://www.cns11643.gov.tw/) — components, stroke order, zhuyin, syllable recordings | reference   | OGDL v1 or SIL OFL 1.1                      |
| [小學堂](https://xiaoxue.iis.sinica.edu.tw/) — 廣韻 rhyme tables, Academia Sinica                        | reference   | Public Domain Mark 1.0                      |
| [立法院開放資料](https://data.ly.gov.tw/) — Legislative Yuan Open Data                                   | colloquial  | OGDL v1                                     |
| [新北市政府開放資料](https://data.ntpc.gov.tw/) — New Taipei City press releases                         | publicistic | Copyright Act art. 9 + OGDL v1              |
| [Mozilla Common Voice](https://commonvoice.mozilla.org/) (zh-TW)                                         | colloquial  | CC0 1.0                                     |
| [維基百科](https://zh.wikipedia.org/) — Chinese Wikipedia                                                | academic    | CC BY-SA 4.0                                |
| [維基詞典](https://en.wiktionary.org/) — English Wiktionary, Chinese entries                             | academic    | CC BY-SA 4.0                                |
| [維基導遊](https://zh.wikivoyage.org/) — Wikivoyage, Taiwan articles                                     | publicistic | CC BY-SA 4.0                                |
| [維基文庫](https://zh.wikisource.org/) — Taiwanese vernacular literature                                 | literary    | public domain                               |

### Non-commercial or unresolved licenses

Used for frequency statistics and model fitting only. No text from these
sources is redistributed.

| Source                                                                           | Register    | License                                                     |
| -------------------------------------------------------------------------------- | ----------- | ----------------------------------------------------------- |
| [TED](https://www.ted.com/) — TED2020 subtitles                                  | academic    | CC BY-NC-ND 4.0                                             |
| Taiwan Text Excellence — Taiwanese news, published as a research dataset         | publicistic | CC BY-NC-SA 4.0                                             |
| [OPUS](https://opus.nlpl.eu/) — OpenSubtitles, zh-TW portion                     | subtitles   | rights held by the film rightsholders                       |
| PTT Gossiping corpus — forum threads, published as a research dataset            | internet    | Apache-2.0 for the corpus; post authors' rights not cleared |
| [YouTube](https://www.youtube.com/) — comments, read through the public Data API | internet    | rights held by the comment authors                          |
| [方格子 vocus](https://vocus.cc/) — contemporary prose                           | literary    | rights held by the article authors                          |
| [台灣光華雜誌](https://www.taiwan-panorama.com/) — Taiwan Panorama               | publicistic | unresolved                                                  |

The application separates the two classes at import and records the license of
every source beside the material derived from it.

Each source also carries four independent labels, `medium`, `production`,
`formality` and `purpose`, besides its register. To build the full model, written to
`corpus_frequency_full.json`, run `build_frequency.rb` with
`FREQUENCY_PRODUCTION=native,converted,translated`.

## Origin filter

The filter that keeps only Taiwanese text is the
[twfilter](https://github.com/taiwan-corpora/twfilter) gem. The application loads the
same gem, so both sides agree on sentence boundaries, characters and vocabulary.
`lib/origin_filter.rb`, `lib/sentences.rb` and `lib/registers.rb` are thin adapters
over it. The measurements are in [METHOD.md](METHOD.md#origin-filter).

## License

The code is under the [Apache License 2.0](LICENSE). The sources keep their own
licenses, listed above.
