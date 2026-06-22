# 数据源与许可（dictionary.sqlite）

`Tts/Resources/dictionary.sqlite` 由 `tools/build_dictionary.py` 在构建期生成，
打包进 app（离线使用）。以下数据源**必须在 app 的「关于」页与本仓库中署名**。

| 数据源 | 用途 | 许可 | 署名要求 |
|---|---|---|---|
| **Jun Da, Modern Chinese Character Frequency List** (`Which=MO`) <br> https://lingua.mtsu.edu/chinese-computing/statistics/char/list.php | 常用字范围 + 字频排序（同音字/组词排序） | 学术免费使用 | 注明 "Jun Da, Modern Chinese Character Frequency List" |
| **CC-CEDICT** <br> https://www.mdbg.net/chinese/dictionary?page=cc-cedict | 词表（组词来源） | **CC BY-SA 4.0** | 署名 MDBG / CC-CEDICT；若**修改并再分发数据本身**需同协议（ShareAlike）。app 源码不受 ShareAlike 影响，但须保留署名。 |
| **pypinyin** <br> https://github.com/mozillazg/python-pinyin | 字→拼音（含异读、词内上下文读音） | MIT | 仅构建期工具，不随 app 分发；建议致谢 |

## 重新构建

```bash
python3 -m venv tools/.venv
tools/.venv/bin/pip install -r tools/requirements.txt
tools/.venv/bin/python tools/build_dictionary.py --dialect mandarin --script simplified
# 产物: Tts/Resources/dictionary.sqlite (~1.5 MB)
```

源文件缓存于 `tools/sources/`（已 gitignore，首次运行自动下载）。

## 表结构

- `meta(key,value)` — 构建信息与数据源版本
- `characters(char PK, freq_rank, primary_reading)` — 常用字（前 6000）
- `readings(char, syllable_tone, display, is_primary)` — 每字读音；多音字多行；`syllable_tone` 为归一化音节键（数字调，轻声=5，ü→v），`display` 为带调号拼音（仅 UI 备选）
- `homophones(syllable_tone, homo_char, homo_freq, homo_example)` — 按音节预存的常用同音字（其**主读音**命中该音节，前 3000 常用字），`homo_example` 为该字的一个常用组词
- `example_words(char, syllable_tone, word, word_pinyin, word_freq)` — 组词；`word_freq` 实为**简易度评分（越小越简单/常用）**，运行时 `ORDER BY word_freq ASC` 取最佳

## 已知取舍（v1）

- 仅普通话 + 简体。粤语/繁体为日后单独构建（需 jyutping/`kCantonese` 与粤语字频，重算同音字）。
- 同音字只匹配**主读音**命中的字，避免把"靠生僻读音才同音"的字推给外婆（更可信，但部分音节会无同音字——普通话本身如此）。
- 生僻读音（如 行 hàng、还 fú）多数无常用组词；app 默认只展示主读音 + 有组词的读音，以免结果页杂乱。
- 组词"简易度"用组成字的字频近似（无独立词频表），v1 足够，日后可接入词频列表改进。
