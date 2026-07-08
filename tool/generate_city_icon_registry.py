#!/usr/bin/env python3
"""从 china.geojson 生成城市图标注册表；已有 Wikimedia 源的尝试下载到 assets/city_icons/{adcode}.jpg。"""

from __future__ import annotations

import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GEOJSON = ROOT / "assets" / "china.geojson"
ICON_DIR = ROOT / "assets" / "city_icons"
OUT_DART = ROOT / "lib" / "data" / "city_icon_registry.g.dart"

ALIASES: dict[str, str] = {
    "延边朝鲜族自治州": "延边",
    "恩施土家族苗族自治州": "恩施",
    "湘西土家族苗族自治州": "湘西",
    "阿坝藏族羌族自治州": "阿坝",
    "甘孜藏族自治州": "甘孜",
    "凉山彝族自治州": "凉山",
    "黔西南布依族苗族自治州": "黔西南",
    "黔东南苗族侗族自治州": "黔东南",
    "黔南布依族苗族自治州": "黔南",
    "楚雄彝族自治州": "楚雄",
    "红河哈尼族彝族自治州": "红河",
    "文山壮族苗族自治州": "文山",
    "西双版纳傣族自治州": "西双版纳",
    "大理白族自治州": "大理",
    "德宏傣族景颇族自治州": "德宏",
    "怒江傈僳族自治州": "怒江",
    "迪庆藏族自治州": "迪庆",
    "临夏回族自治州": "临夏",
    "甘南藏族自治州": "甘南",
    "海北藏族自治州": "海北",
    "黄南藏族自治州": "黄南",
    "海南藏族自治州": "海南州",
    "果洛藏族自治州": "果洛",
    "玉树藏族自治州": "玉树",
    "海西蒙古族藏族自治州": "海西",
    "昌吉回族自治州": "昌吉",
    "博尔塔拉蒙古自治州": "博尔塔拉",
    "巴音郭楞蒙古自治州": "巴音郭楞",
    "克孜勒苏柯尔克孜自治州": "克孜勒苏",
    "伊犁哈萨克自治州": "伊犁",
    "大兴安岭地区": "大兴安岭",
    "神农架林区": "神农架",
    "定安县": "定安",
    "屯昌县": "屯昌",
    "澄迈县": "澄迈",
    "临高县": "临高",
    "白沙黎族自治县": "白沙",
    "昌江黎族自治县": "昌江",
    "乐东黎族自治县": "乐东",
    "陵水黎族自治县": "陵水",
    "保亭黎族苗族自治县": "保亭",
    "琼中黎族苗族自治县": "琼中",
    "阿里地区": "阿里",
    "阿克苏地区": "阿克苏",
    "喀什地区": "喀什",
    "和田地区": "和田",
    "塔城地区": "塔城",
    "阿勒泰地区": "阿勒泰",
}

SPECIAL = {
    "11": ("北京", "110000"),
    "12": ("天津", "120000"),
    "31": ("上海", "310000"),
    "50": ("重庆", "500000"),
    "81": ("香港", "810000"),
    "82": ("澳门", "820000"),
}

SUPPLEMENTAL = {
    "敦煌": "620982",
}

# display 名 -> Wikimedia 文件名（仅已知来源；其余留空）
WIKIMEDIA_FILES: dict[str, str] = {
    "杭州": "West Lake IMG 8795 leifeng pagoda.jpg",
    "三亚": "Tianya Haijiao - 01.jpg",
    "青岛": "Qingdao Pier.jpg",
    "西安": "Terracotta Army (54082562786).jpg",
    "拉萨": "Tibet Potala Palace.JPG",
    "哈尔滨": "Saint Sophia Cathedral Harbin.JPG",
    "乌鲁木齐": "20231218 Xinjiang International Grand Bazaar 01.jpg",
    "海口": "Clock tower in Haikou, China.jpg",
    "大理": "Dali, Three Pagodas (6170293882).jpg",
    "桂林": "Xiangshan Scenic Area 89464-Guilin (44955028752).jpg",
    "敦煌": "Mogao Caves (54378046034).jpg",
    "张家界": "Zhangjiajie National Forest Park.jpg",
    "苏州": "The Humble Administrator's Garden, Suzhou, China (37825378061).jpg",
    "丽江": "Old Town of Lijiang (21005946588).jpg",
    "北海": "Beihai Silver Beach (MIDDLE AND EAST AREA).jpg",
}

USER_AGENT = "GlobeApp/1.0 (city icon registry generator)"


def normalize(name: str) -> str:
    n = name.strip()
    if not n:
        return n
    if n in ALIASES:
        return ALIASES[n]
    n = re.sub(r"(市|地区|盟|特别行政区)$", "", n)
    n = re.sub(r"(县|林区)$", "", n)
    n = re.sub(r"(黎族自治县|黎族苗族自治县)$", "", n)
    return n


def download_icon(adcode: str, file_name: str) -> bool:
    url = (
        "https://commons.wikimedia.org/wiki/Special:FilePath/"
        + urllib.parse.quote(file_name)
        + "?width=320"
    )
    dest = ICON_DIR / f"{adcode}.jpg"
    if dest.exists() and dest.stat().st_size > 1024:
        return True
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = resp.read()
        if len(data) < 1024:
            return False
        dest.write_bytes(data)
        return True
    except Exception as exc:  # noqa: BLE001
        print(f"skip {adcode} ({file_name}): {exc}")
        return False


def main() -> None:
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    with GEOJSON.open(encoding="utf-8") as f:
        data = json.load(f)

    name_to_adcode: dict[str, str] = {}
    unique: dict[str, dict] = {}
    for feat in data["features"]:
        p = feat.get("properties") or {}
        ad = str(p.get("adcode", "")).strip()
        if ad:
            unique[ad] = p

    for ad, p in unique.items():
        if p.get("level") != "city" or not p.get("center"):
            continue
        if ad[:2] in SPECIAL:
            continue
        display = normalize(p.get("name", ""))
        if display:
            name_to_adcode[display] = ad

    for prefix, (display, adcode) in SPECIAL.items():
        name_to_adcode[display] = adcode

    for display, adcode in SUPPLEMENTAL.items():
        name_to_adcode[display] = adcode

    # 迁移旧拼音文件名 -> adcode.jpg
    legacy = {
        "hangzhou": "330100",
        "sanya": "460200",
        "qingdao": "370200",
        "xian": "610100",
        "lhasa": "540100",
        "harbin": "230100",
        "urumqi": "650100",
        "haikou": "460100",
        "dali": "532900",
        "guilin": "450300",
        "dunhuang": "620982",
        "zhangjiajie": "430800",
        "suzhou": "320500",
        "lijiang": "530700",
        "beihai": "450500",
    }
    for slug, adcode in legacy.items():
        src = ICON_DIR / f"{slug}.jpg"
        dest = ICON_DIR / f"{adcode}.jpg"
        if src.exists() and not dest.exists():
            src.rename(dest)

    for display, file_name in WIKIMEDIA_FILES.items():
        adcode = name_to_adcode.get(display)
        if not adcode:
            continue
        ok = download_icon(adcode, file_name)
        print(f"{'ok' if ok else 'miss'} {display} -> {adcode}.jpg")
        time.sleep(2)

    available = sorted(
        p.stem for p in ICON_DIR.glob("*.jpg") if p.stat().st_size > 1024
    )

    lines = [
        "// GENERATED by tool/generate_city_icon_registry.py — do not edit by hand.",
        "const Map<String, String> kCityDisplayNameToAdcode = {",
    ]
    for name in sorted(name_to_adcode):
        lines.append(f"  '{name}': '{name_to_adcode[name]}',")
    lines.append("};")
    lines.append("")
    lines.append("const Set<String> kAvailableCityIconAdcodes = {")
    for ad in available:
        lines.append(f"  '{ad}',")
    lines.append("};")
    lines.append("")

    OUT_DART.write_text("\n".join(lines), encoding="utf-8")
    print(f"registry: {len(name_to_adcode)} cities, {len(available)} icons -> {OUT_DART}")


if __name__ == "__main__":
    main()
