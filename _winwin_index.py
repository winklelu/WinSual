# -*- coding: utf-8 -*-
# 產生 docs/winwin-index.json，給 WinWin 的「相關文章／新文章／站內搜尋」使用
# 由 _post-render.R 在每次 quarto render 之後呼叫，不需要手動執行
import base64, datetime, html, json, re, urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DOCS = ROOT / "docs"


def strip_tags(s):
    return html.unescape(re.sub(r"<[^>]+>", " ", s)).split()


def text(s):
    return " ".join(strip_tags(s))


def posts():
    page = (DOCS / "blog" / "index.html").read_text(encoding="utf-8")
    out = []
    for m in re.finditer(r'<div class="quarto-post[^"]*"[^>]*data-categories="([^"]*)"[^>]*data-listing-date-sort="(\d+)"', page):
        block = page[m.end(): m.end() + 4000]
        a = re.search(r'<h3 class="no-anchor listing-title">\s*<a href="([^"]+)"[^>]*>(.*?)</a>', block, re.S)
        if not a:
            continue
        href = a.group(1).replace("../", "", 1)
        try:
            cats = urllib.parse.unquote(base64.b64decode(m.group(1)).decode("utf-8")).split(",")
        except Exception:
            cats = []
        date = datetime.datetime.fromtimestamp(int(m.group(2)) / 1000).strftime("%Y-%m-%d")
        out.append({"title": text(a.group(2)), "href": href, "date": date, "categories": [c for c in cats if c]})
    return out


def tools():
    page = (ROOT / "winviz.html").read_text(encoding="utf-8")
    out = []
    for m in re.finditer(r'<div class="viz-card[^"]*" data-category="([^"]+)">', page):
        block = page[m.end(): m.end() + 5000]
        nxt = block.find('<div class="viz-card')
        if nxt > 0:
            block = block[:nxt]
        t = re.search(r'<h3 class="card-title">(.*?)</h3>', block, re.S)
        if not t:
            continue
        d = re.search(r'<p class="card-desc">(.*?)</p>', block, re.S)
        pills = [text(p) for p in re.findall(r'<span class="tech-pill">(.*?)</span>', block, re.S)]
        out.append({"title": text(t.group(1)), "desc": text(d.group(1)) if d else "",
                    "stage": m.group(1), "keywords": pills})
    return out


data = {"generated": datetime.date.today().isoformat(), "posts": posts(), "tools": tools()}
(DOCS / "winwin-index.json").write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
print(f"✅ docs/winwin-index.json: {len(data['posts'])} posts, {len(data['tools'])} tools")
