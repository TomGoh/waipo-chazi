#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
build_dictionary.py — 构建外婆查字 app 的离线发音字典 (SQLite)。

数据源 (放在 tools/sources/，可由 download_sources() 自动抓取):
  - junda_raw.html : Jun Da 现代汉语字频表 (GB2312, <pre> 内 <br> 分行, tab 分列)
                     列: rank \t 字 \t 频次 \t 累计% \t 拼音 \t 释义
  - cedict.txt     : CC-CEDICT (繁 简 [tone-number pinyin] /defs/)  —— 用作"词表"
  - pypinyin       : 提供读音 (单字异读 + 词内上下文读音)

产物: Tts/Resources/dictionary.sqlite
  meta(key, value)
  characters(char PK, freq_rank, primary_reading)
  readings(char, syllable_tone, display, is_primary)         -- 复合键 (char, syllable_tone)
  homophones(syllable_tone, homo_char, homo_freq, homo_example)
  example_words(char, syllable_tone, word, word_pinyin, word_freq)

用法:
  python3 tools/build_dictionary.py --dialect mandarin --script simplified \
      --out Tts/Resources/dictionary.sqlite

注意: v1 仅支持 dialect=mandarin / script=simplified (已锁定)。其余值会报错。
"""
import argparse
import os
import re
import sqlite3
import sys
import urllib.request
from datetime import datetime, timezone

from pypinyin import pinyin, Style

# ---------------------------------------------------------------------------
# 配置
# ---------------------------------------------------------------------------
HERE = os.path.dirname(os.path.abspath(__file__))
SOURCES = os.path.join(HERE, "sources")

CHAR_UNIVERSE = 6000      # characters 表收录的常用字数量 (按 Jun Da 字频前 N)
HOMOPHONE_POOL = 4500     # 可作为"外婆可能认得的同音字"展示的常用字范围 (前 N)
HOMOPHONES_PER_SYLLABLE = 10   # 每个音节预存的同音字数 (运行时排除目标字后取 6)
EXAMPLES_PER_READING = 2  # 每个读音保留的组词数

JUNDA_URL = "https://lingua.mtsu.edu/chinese-computing/statistics/char/list.php?Which=MO"
CEDICT_URL = "https://www.mdbg.net/chinese/export/cedict/cedict_1_0_ts_utf-8_mdbg.txt.gz"
JIEBA_URL = "https://raw.githubusercontent.com/fxsjy/jieba/master/jieba/dict.txt"  # 词频(用于组词排序)

HAN_WORD_RE = re.compile(r"^[一-鿿]{2,4}$")  # 2-4 个汉字的词
HAN_CHAR_RE = re.compile(r"^[一-鿿]$")

# 适老化内容过滤
PARTICLES = set("的了着吗呢吧啊嘛呀哦兮哩咯啦喽矣")            # 含语气/结构助词的组词不自然，压后
VULGAR_WORDS = {"妈的", "他妈", "你妈", "卧槽", "傻逼", "牛逼",
                "二逼", "装逼", "操蛋", "屌丝", "逼格", "煞笔", "我操"}
VULGAR_WORD_CHARS = set("屌屄婊嫖娼妓")                       # 例词含这些字直接剔除
VULGAR_HOMO_CHARS = set("屌屄婊嫖娼妓淫荡骚屁賤贱")           # 单独展示的同音字里剔除


def log(msg):
    print(msg, flush=True)


# ---------------------------------------------------------------------------
# 0. 下载数据源 (缺失时)
# ---------------------------------------------------------------------------
def download_sources():
    os.makedirs(SOURCES, exist_ok=True)
    junda = os.path.join(SOURCES, "junda_raw.html")
    cedict = os.path.join(SOURCES, "cedict.txt")
    cedict_gz = os.path.join(SOURCES, "cedict.txt.gz")
    jieba = os.path.join(SOURCES, "jieba_dict.txt")

    if not os.path.exists(junda):
        log(f"下载 Jun Da 字频表 -> {junda}")
        urllib.request.urlretrieve(JUNDA_URL, junda)
    if not os.path.exists(cedict):
        log(f"下载 CC-CEDICT -> {cedict_gz}")
        urllib.request.urlretrieve(CEDICT_URL, cedict_gz)
        import gzip, shutil
        with gzip.open(cedict_gz, "rb") as fi, open(cedict, "wb") as fo:
            shutil.copyfileobj(fi, fo)
    if not os.path.exists(jieba):
        log(f"下载 jieba 词频 -> {jieba}")
        urllib.request.urlretrieve(JIEBA_URL, jieba)
    return junda, cedict, jieba


# ---------------------------------------------------------------------------
# 1. 读音归一化
# ---------------------------------------------------------------------------
def norm_syllable(tone3: str) -> str:
    """pypinyin TONE3 输出 -> 归一化音节键。
    'xing2'->'xing2'; 'de'(轻声,无数字)->'de5'; 'lv4'(ü已转v)->'lv4'。"""
    s = tone3.strip().lower()
    if not s:
        return ""
    if s[-1].isdigit():
        return s
    return s + "5"


def char_readings(ch: str):
    """返回 [(syllable_tone, display)]，按常用度排序 (index 0 = 最常用)。"""
    t3 = pinyin(ch, style=Style.TONE3, heteronym=True)
    tm = pinyin(ch, style=Style.TONE, heteronym=True)
    if not t3 or not t3[0]:
        return []
    t3_list = t3[0]
    tm_list = tm[0] if tm and tm[0] else t3_list
    out = []
    seen = set()
    for i, raw in enumerate(t3_list):
        syl = norm_syllable(raw)
        if not syl or syl in seen:
            continue
        seen.add(syl)
        disp = tm_list[i] if i < len(tm_list) else raw
        out.append((syl, disp))
    return out


# ---------------------------------------------------------------------------
# 2. 解析 Jun Da 字频
# ---------------------------------------------------------------------------
def parse_junda(path):
    """-> dict 字 -> rank (1-based)。"""
    raw = open(path, "rb").read()
    text = raw.decode("gb18030", errors="replace")
    m = re.search(r"<pre>(.*?)</pre>", text, re.IGNORECASE | re.DOTALL)
    body = m.group(1) if m else text
    rows = re.split(r"<br\s*/?>", body, flags=re.IGNORECASE)
    freq = {}
    for row in rows:
        row = row.strip()
        if not row:
            continue
        cols = row.split("\t")
        if len(cols) < 2:
            continue
        rank_s, ch = cols[0].strip(), cols[1].strip()
        if not rank_s.isdigit() or not HAN_CHAR_RE.match(ch):
            continue
        rank = int(rank_s)
        if ch not in freq:
            freq[ch] = rank
    return freq


# ---------------------------------------------------------------------------
# 3. 解析 CC-CEDICT -> 简体词表
# ---------------------------------------------------------------------------
def parse_cedict_words(path):
    """-> 去重的简体词集合 (2-4 个汉字)。"""
    words = set()
    with open(path, encoding="utf-8") as f:
        for line in f:
            if line.startswith("#") or not line.strip():
                continue
            # 繁 简 [pinyin] /defs/
            parts = line.split(" ", 2)
            if len(parts) < 3:
                continue
            simp = parts[1].strip()
            if HAN_WORD_RE.match(simp):
                words.add(simp)
    return words


def parse_jieba(path):
    """jieba dict.txt -> dict 词 -> (freq, pos)。格式: '银行 7684 n'。"""
    out = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            cols = line.split()
            if len(cols) >= 2 and cols[1].isdigit():
                out[cols[0]] = (int(cols[1]), cols[2] if len(cols) > 2 else "")
    return out


def word_readings(word: str):
    """词内每个字的 (syllable_tone, display)，上下文消歧。
    返回 (syllables, displays) 或 (None, None) 若长度不匹配。"""
    t3 = pinyin(word, style=Style.TONE3)        # 无 heteronym -> 上下文读音
    tm = pinyin(word, style=Style.TONE)
    if len(t3) != len(word) or len(tm) != len(word):
        return None, None
    syls = [norm_syllable(x[0]) for x in t3]
    disp = [x[0] for x in tm]
    return syls, disp


# ---------------------------------------------------------------------------
# 主构建
# ---------------------------------------------------------------------------
def build(out_path, dialect, script):
    if dialect != "mandarin" or script != "simplified":
        sys.exit(f"v1 仅支持 mandarin/simplified，收到 {dialect}/{script}")

    junda_path, cedict_path, jieba_path = download_sources()

    log("解析 Jun Da 字频…")
    freq = parse_junda(junda_path)
    log(f"  字频表共 {len(freq)} 字")
    # 常用字范围 (按 rank)
    universe = {ch: r for ch, r in freq.items() if r <= CHAR_UNIVERSE}
    log(f"  收录常用字 (前 {CHAR_UNIVERSE}): {len(universe)}")

    log("计算每字读音 (pypinyin)…")
    # char -> list[(syllable, display, is_primary)]
    char_read = {}
    char_primary = {}
    for ch in universe:
        rs = char_readings(ch)
        if not rs:
            continue
        char_read[ch] = rs
        char_primary[ch] = rs[0][0]

    log("解析 CC-CEDICT 词表…")
    words = parse_cedict_words(cedict_path)
    log(f"  候选简体词 (2-4 字): {len(words)}")

    log("解析 jieba 词频…")
    jieba = parse_jieba(jieba_path)
    log(f"  jieba 词条: {len(jieba)}")

    log("计算组词读音并按 (字, 读音) 归桶…")
    # (char, syllable) -> list[(sort_key, word, word_pinyin_display)]，sort_key 越小越好
    examples = {}

    def word_sort_key(w):
        jfreq, _ = jieba.get(w, (0, ""))
        key = -jfreq                                  # 词频高者优先（最自然）
        key += (len(w) - 2) * 8000                    # 偏好双字词
        key += sum(50000 for c in w if c in PARTICLES)  # 含助词的别扭组合压后
        if jfreq == 0:
            key += 500000                             # jieba 未收录（多为生僻/专名）压后
        return key

    n = 0
    for w in words:
        n += 1
        if n % 20000 == 0:
            log(f"    …{n}/{len(words)}")
        if w in VULGAR_WORDS or any(c in VULGAR_WORD_CHARS for c in w):
            continue
        syls, disp = word_readings(w)
        if syls is None:
            continue
        sc = word_sort_key(w)
        wp = " ".join(disp)
        for i, c in enumerate(w):
            if c not in universe:
                continue
            key = (c, syls[i])
            examples.setdefault(key, []).append((sc, w, wp))

    # 每桶按分数排序、按词去重（如“妈妈”两字相同会重复入桶）、保留前 N
    for key, lst in examples.items():
        lst.sort(key=lambda t: t[0])
        seen, dedup = set(), []
        for sc, w, wp in lst:
            if w in seen:
                continue
            seen.add(w)
            dedup.append((sc, w, wp))
        examples[key] = dedup[:EXAMPLES_PER_READING]

    # 每个字的"最佳组词" (用其主读音桶)，给同音字展示用
    best_word_for_char = {}
    for ch, prim in char_primary.items():
        lst = examples.get((ch, prim))
        if lst:
            best_word_for_char[ch] = lst[0][1]

    log("构建同音字索引…")
    # syllable -> 按字频排序的常用字 (主读音命中该音节)
    homo_pool = {}
    for ch, prim in char_primary.items():
        if ch in VULGAR_HOMO_CHARS:
            continue
        r = freq.get(ch, 99999)
        if r <= HOMOPHONE_POOL:
            homo_pool.setdefault(prim, []).append((r, ch))
    for syl, lst in homo_pool.items():
        lst.sort(key=lambda t: t[0])

    # ----- 写 SQLite -----
    log(f"写出 SQLite -> {out_path}")
    if os.path.exists(out_path):
        os.remove(out_path)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    con = sqlite3.connect(out_path)
    cur = con.cursor()
    cur.executescript("""
        PRAGMA journal_mode = OFF;
        PRAGMA synchronous = OFF;
        CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
        CREATE TABLE characters (
            char TEXT PRIMARY KEY,
            freq_rank INTEGER,
            primary_reading TEXT
        );
        CREATE TABLE readings (
            char TEXT, syllable_tone TEXT, display TEXT, is_primary INTEGER,
            PRIMARY KEY (char, syllable_tone)
        );
        CREATE TABLE homophones (
            syllable_tone TEXT, homo_char TEXT, homo_freq INTEGER, homo_example TEXT
        );
        CREATE TABLE example_words (
            char TEXT, syllable_tone TEXT, word TEXT, word_pinyin TEXT, word_freq INTEGER
        );
    """)

    # characters + readings
    for ch, rs in char_read.items():
        cur.execute(
            "INSERT INTO characters(char, freq_rank, primary_reading) VALUES (?,?,?)",
            (ch, freq.get(ch), char_primary[ch]),
        )
        for i, (syl, disp) in enumerate(rs):
            cur.execute(
                "INSERT OR IGNORE INTO readings(char, syllable_tone, display, is_primary) VALUES (?,?,?,?)",
                (ch, syl, disp, 1 if i == 0 else 0),
            )

    # example_words
    for (ch, syl), lst in examples.items():
        for sc, w, wp in lst:
            cur.execute(
                "INSERT INTO example_words(char, syllable_tone, word, word_pinyin, word_freq) VALUES (?,?,?,?,?)",
                (ch, syl, w, wp, sc),
            )

    # homophones (每音节前 N)
    for syl, lst in homo_pool.items():
        for r, ch in lst[:HOMOPHONES_PER_SYLLABLE]:
            cur.execute(
                "INSERT INTO homophones(syllable_tone, homo_char, homo_freq, homo_example) VALUES (?,?,?,?)",
                (syl, ch, r, best_word_for_char.get(ch)),
            )

    # 索引
    cur.executescript("""
        CREATE INDEX idx_readings_char ON readings(char);
        CREATE INDEX idx_readings_syl ON readings(syllable_tone, is_primary);
        CREATE INDEX idx_homo_syl ON homophones(syllable_tone, homo_freq);
        CREATE INDEX idx_ex_char ON example_words(char, syllable_tone);
    """)

    # meta
    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    import pypinyin as _pp
    meta = {
        "dialect": dialect,
        "script": script,
        "built_at": now,
        "char_universe": str(CHAR_UNIVERSE),
        "homophone_pool": str(HOMOPHONE_POOL),
        "source_junda": "Jun Da, Modern Chinese Character Frequency List (Which=MO)",
        "source_cedict": "CC-CEDICT (CC BY-SA 4.0, MDBG)",
        "source_pypinyin": f"pypinyin {_pp.__version__} (MIT)",
        "n_characters": str(len(char_read)),
    }
    for k, v in meta.items():
        cur.execute("INSERT INTO meta(key, value) VALUES (?,?)", (k, v))

    con.commit()
    cur.execute("VACUUM")
    con.commit()

    # ----- 校验 -----
    validate(cur, char_read, char_primary, examples)
    con.close()

    size = os.path.getsize(out_path)
    log(f"完成: {out_path}  ({size/1024:.0f} KB, {len(char_read)} 字)")


def validate(cur, char_read, char_primary, examples):
    log("校验…")
    # 1) 每个字 >=1 读音
    miss = cur.execute(
        "SELECT count(*) FROM characters c WHERE NOT EXISTS "
        "(SELECT 1 FROM readings r WHERE r.char=c.char)"
    ).fetchone()[0]
    assert miss == 0, f"{miss} 个字无读音"

    # 2) 多音字的各读音有组词的比例 (软指标)
    poly = {ch: rs for ch, rs in char_read.items() if len(rs) > 1}
    total_poly_readings = sum(len(rs) for rs in poly.values())
    with_word = 0
    for ch, rs in poly.items():
        for syl, _ in rs:
            if (ch, syl) in examples:
                with_word += 1
    log(f"  多音字读音总数 {total_poly_readings}，有组词 {with_word} "
        f"({100*with_word/max(1,total_poly_readings):.1f}%)")

    # 3) 抽查
    for ch in ["行", "重", "长", "还", "乐", "银", "好", "的"]:
        rows = cur.execute(
            "SELECT syllable_tone, display, is_primary FROM readings WHERE char=? "
            "ORDER BY is_primary DESC", (ch,)).fetchall()
        homo = {}
        ex = {}
        for syl, disp, _ in rows:
            hs = cur.execute(
                "SELECT homo_char FROM homophones WHERE syllable_tone=? AND homo_char!=? "
                "ORDER BY homo_freq LIMIT 6", (syl, ch)).fetchall()
            homo[disp] = "".join(h[0] for h in hs)
            ws = cur.execute(
                "SELECT word FROM example_words WHERE char=? AND syllable_tone=? "
                "ORDER BY word_freq LIMIT 2", (ch, syl)).fetchall()
            ex[disp] = "/".join(w[0] for w in ws)
        readings_str = "  ".join(
            f"{disp}[同音:{homo[disp]}][组词:{ex[disp]}]" for _, disp, _ in rows)
        log(f"    {ch}: {readings_str}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dialect", default="mandarin")
    ap.add_argument("--script", default="simplified")
    ap.add_argument(
        "--out",
        default=os.path.join(os.path.dirname(HERE), "Tts", "Resources", "dictionary.sqlite"),
    )
    args = ap.parse_args()
    build(args.out, args.dialect, args.script)


if __name__ == "__main__":
    main()
