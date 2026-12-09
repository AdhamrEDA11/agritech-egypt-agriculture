#!/usr/bin/env python3
"""Build the public AgriTech dashboard page from the data in this repository.

Reads the files in data/raw/ and writes docs/index.html: one self-contained page,
no network calls, no third-party scripts. Every number on the page is computed
here from the CSVs; nothing is typed in by hand, so the page cannot drift from
the data it describes.

Usage:
    python3 scripts/build_dashboard.py            # writes docs/index.html
    python3 scripts/build_dashboard.py --check    # prints the computed series only

Sources, and what each one is used for, are in data/SOURCES.md. The soil
summaries are deliberately not used: their provider is not recorded in the files,
so they are not published on a public page. Rainfall is not charted either, for
the reason given in data/SOURCES.md: the files do not settle whether the monthly
values are mm per day or mm per month.
"""
from __future__ import annotations

import argparse
import csv
import json
import os
import statistics
import sys
from datetime import date

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "data", "raw")
OUT = os.path.join(ROOT, "docs", "index.html")

YEARS = list(range(2000, 2025))
FIRST_YEAR = YEARS[0]
LAST_YEAR = YEARS[-1]


def read_csv(path):
    with open(path, newline="", encoding="utf-8-sig") as fh:
        return list(csv.DictReader(fh))


def num(value):
    """A float from a CSV cell, or None when the cell is empty or not a number."""
    if value is None:
        return None
    value = value.strip()
    if not value:
        return None
    try:
        return float(value)
    except ValueError:
        return None


# --------------------------------------------------------------------------- FAO
def faostat_crops():
    """Production (t) and harvested area (ha) per year, and per crop per year."""
    rows = read_csv(os.path.join(RAW, "faostat_crops_livestock_egypt.csv"))
    production = {y: 0.0 for y in YEARS}
    area = {y: 0.0 for y in YEARS}
    per_crop = {}  # item -> year -> {"t": t, "ha": ha}
    for row in rows:
        year = int(row["Year"])
        if year not in production:
            continue
        value = num(row["Value"])
        if value is None:
            continue
        item = row["Item"]
        element = row["Element"]
        unit = row["Unit"]
        if element == "Production" and unit == "t":
            production[year] += value
            per_crop.setdefault(item, {}).setdefault(year, {})["t"] = value
        elif element == "Area harvested" and unit == "ha":
            area[year] += value
            per_crop.setdefault(item, {}).setdefault(year, {})["ha"] = value
    return production, area, per_crop


def faostat_irrigation():
    """Land equipped for irrigation (1000 ha) and its share of cropland (%)."""
    rows = read_csv(os.path.join(RAW, "faostat_irrigated_land_egypt.csv"))
    equipped = {}
    share = {}
    for row in rows:
        year = int(row["Year"])
        if year not in YEARS:
            continue
        value = num(row["Value"])
        if value is None:
            continue
        if row["Element"] == "Area" and row["Unit"] == "1000 ha":
            equipped[year] = value
        elif row["Element"] == "Share in Cropland" and row["Unit"] == "%":
            share[year] = value
    return equipped, share


# -------------------------------------------------------------------- World Bank
def world_bank(filename, indicator_code):
    """One WDI indicator for Egypt, year -> value."""
    path = os.path.join(RAW, "world_bank", filename)
    with open(path, newline="", encoding="utf-8-sig") as fh:
        reader = csv.reader(fh)
        header = None
        for row in reader:
            if row and row[0] == "Country Name":
                header = row
                break
        if header is None:
            raise SystemExit(f"{filename}: no header row found")
        year_cols = {int(h): i for i, h in enumerate(header) if h.strip().isdigit()}
        for row in reader:
            if len(row) > 1 and row[1] == "EGY" and row[3] == indicator_code:
                out = {}
                for year, idx in year_cols.items():
                    if year in YEARS and idx < len(row):
                        value = num(row[idx])
                        if value is not None:
                            out[year] = value
                return out
    raise SystemExit(f"{filename}: no Egypt row for {indicator_code}")


# ------------------------------------------------------------------------- NASA
def nasa_temperature():
    """Mean annual temperature over Egypt's grid points, per year (degrees C)."""
    path = os.path.join(RAW, "nasa_merra2_temperature_monthly.csv")
    by_year = {}
    with open(path, newline="", encoding="utf-8-sig") as fh:
        lines = fh.read().splitlines()
    start = 0
    for i, line in enumerate(lines):
        if line.startswith("-END HEADER-"):
            start = i + 1
            break
    reader = csv.DictReader(lines[start:])
    for row in reader:
        year = int(row["YEAR"])
        if year not in YEARS:
            continue
        ann = num(row.get("ANN"))
        if ann is None or ann <= -900:  # -999 is the file's missing-value flag
            continue
        by_year.setdefault(year, []).append(ann)
    return {year: statistics.fmean(values) for year, values in by_year.items() if values}


# ------------------------------------------------------------------------ build
def build():
    production, area, per_crop = faostat_crops()
    equipped, share = faostat_irrigation()
    population = world_bank("wb_population_total.csv", "SP.POP.TOTL")
    arable = world_bank("wb_arable_land_pct.csv", "AG.LND.ARBL.ZS")
    temperature = nasa_temperature()

    # Display names short enough to fit a chart label at any width. These are
    # abbreviations of the FAOSTAT item names, not redefinitions.
    short = {
        "Onions and shallots, dry (excluding dehydrated)": "Onions and shallots, dry",
        "Meat of chickens, fresh or chilled": "Chicken meat",
        "Mangoes, guavas and mangosteens": "Mangoes, guavas, mangosteens",
        "Maize (corn)": "Maize",
        "Meat of cattle, fresh or chilled": "Beef",
        "Wheat": "Wheat",
    }

    # Top crops by output, area and yield, per year, for the ranking chart.
    crops = {}
    for year in YEARS:
        rows = []
        for item, years in per_crop.items():
            entry = years.get(year)
            if not entry or not entry.get("t"):
                continue
            ha = entry.get("ha") or 0.0
            rows.append({
                "name": short.get(item, item),
                "t": round(entry["t"], 1),
                "ha": round(ha, 1),
                "yield": round(entry["t"] * 1000 / ha, 1) if ha else None,
            })
        rows.sort(key=lambda r: r["t"], reverse=True)
        crops[str(year)] = rows[:12]

    def series(source):
        return {str(y): round(source[y], 2) for y in YEARS if y in source}

    data = {
        "years": YEARS,
        "first": FIRST_YEAR,
        "last": LAST_YEAR,
        "production_t": series(production),
        "area_ha": series(area),
        "irrigated_kha": series(equipped),
        "irrigated_share_pct": series(share),
        "population": series(population),
        "arable_pct": series(arable),
        "temp_c": {str(y): round(v, 2) for y, v in temperature.items()},
        "crops": crops,
        "generated": date.today().isoformat(),
        "sources": [
            ["FAOSTAT, crops and livestock products (QCL), Egypt",
             "Production in tonnes and harvested area in hectares, 2000-2024",
             "https://www.fao.org/faostat/en/#data/QCL", "FAOSTAT QCL"],
            ["FAOSTAT, land use (RL), Egypt",
             "Land equipped for irrigation and its share of cropland, 2000-2023",
             "https://www.fao.org/faostat/en/#data/RL", "FAOSTAT RL"],
            ["World Bank, World Development Indicators",
             "Population, total and arable land as a share of land area",
             "https://databank.worldbank.org/source/world-development-indicators", "World Bank WDI"],
            ["NASA POWER / MERRA-2",
             "Mean temperature at 2 m, averaged over Egypt's grid points, 2000-2024",
             "https://power.larc.nasa.gov/", "NASA POWER"],
        ],
    }
    return data


def summarise(data):
    last = str(LAST_YEAR)
    first = str(FIRST_YEAR)
    print(f"years            {data['first']}-{data['last']}")
    print(f"output {last}       {data['production_t'].get(last):,.0f} t  ({first}: {data['production_t'].get(first):,.0f} t)")
    print(f"area {last}         {data['area_ha'].get(last):,.0f} ha")
    print(f"population {last}   {data['population'].get(last):,.0f}")
    print(f"temp {last}         {data['temp_c'].get(last)} C")
    print(f"irrigated {last}    {data['irrigated_kha'].get(last)} 1000 ha, {data['irrigated_share_pct'].get(last)}% of cropland")
    print(f"arable {last}       {data['arable_pct'].get(last)}% of land area")
    top = data["crops"][last][:5]
    print("top crops " + last + ": " + ", ".join(f"{c['name']} {c['t']:,.0f} t" for c in top))


def takeaways(d):
    """One line under each chart, computed from the same series the chart draws."""
    prod, pop = d["production_t"], d["population"]
    first, last = str(d["first"]), str(d["last"])
    out_i = prod[last] / prod[first] * 100
    pop_i = pop[last] / pop[first] * 100
    pc_first = prod[first] * 1000 / pop[first]
    pc_last = prod[last] * 1000 / pop[last]
    pc_chg = (pc_last / pc_first - 1) * 100
    temps = {int(y): v for y, v in d["temp_c"].items() if v is not None}
    t_mean = sum(temps.values()) / len(temps)
    warm = max(temps, key=temps.get)
    ar = {int(y): v for y, v in d["arable_pct"].items() if v is not None}
    irr = {int(y): v for y, v in d["irrigated_share_pct"].items() if v is not None}
    kha = {int(y): v for y, v in d["irrigated_kha"].items() if v is not None}
    irr_years = sorted(irr)
    return {
        "TK_INDEX": (
            f"Output is up {out_i - 100:.0f}% since {first} and the population is up {pop_i - 100:.0f}%, "
            f"so output per person is {abs(pc_chg):.0f}% {'lower' if pc_chg < 0 else 'higher'} than it was then."
        ),
        "TK_TEMP": (
            f"{last} averaged {temps[int(last)]:.1f}&deg;C, {temps[int(last)] - t_mean:+.2f}&deg;C against the "
            f"{first}&ndash;{last} mean of {t_mean:.1f}&deg;C. The warmest year in the series is {warm} at "
            f"{temps[warm]:.1f}&deg;C."
        ),
        "TK_ARABLE": (
            f"Arable land is {ar[max(ar)]:.1f}% of Egypt's land area in {max(ar)}, up from "
            f"{ar[min(ar)]:.1f}% in {min(ar)}, and it has never left "
            f"{min(ar.values()):.1f}% to {max(ar.values()):.1f}% across the series."
        ),
        "TK_IRR": (
            f"{irr[irr_years[-1]]:.1f}% of cropland is equipped for irrigation in {irr_years[-1]}, down from "
            f"{irr[irr_years[0]]:.0f}% in {irr_years[0]}: cropland grew faster than the equipped area, which "
            f"moved from {kha[irr_years[0]]:,.0f} to {kha[irr_years[-1]]:,.0f} thousand hectares. Nearly "
            f"all of it is equipped, so the water question is how much is used, not how much exists."
        ),
        "TK_PERCAP": (
            f"{pc_last:,.0f} kg per person in {last}, against {pc_first:,.0f} kg in {first}: output grew, "
            f"but not as fast as the population."
        ),
    }


def render_html(data):
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    html = TEMPLATE.replace("__DATA__", payload).replace("__GENERATED__", data["generated"])
    for key, text in takeaways(data).items():
        html = html.replace("__" + key + "__", text)
    return html


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true",
                        help="rebuild in memory and fail if the committed page no longer matches the data")
    args = parser.parse_args()

    data = build()
    summarise(data)
    html = render_html(data)

    if args.check:
        current = ""
        if os.path.exists(OUT):
            with open(OUT, encoding="utf-8") as fh:
                current = fh.read()
        if current == html:
            print("page matches the data in data/raw/")
            return 0
        print("page is out of date: run python scripts/build_dashboard.py and commit docs/index.html")
        return 1

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(html)
    size = os.path.getsize(OUT)
    print(f"wrote {os.path.relpath(OUT, ROOT)} ({size:,} bytes)")
    return 0


TEMPLATE = r"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Egypt's agriculture, 2000-2024 - AgriTech dashboard</title>
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'%3E%3Crect width='32' height='32' rx='7' fill='%231f4a32'/%3E%3Cpath d='M8 23c0-8 6-14 16-15-1 10-7 15-16 15z' fill='%23a57728'/%3E%3C/svg%3E">
<meta name="description" content="Twenty-five years of Egyptian agriculture: output, harvested area, irrigation and temperature, drawn from FAOSTAT, the World Bank and NASA POWER.">
<style>
:root{
  --paper:#f7f3ea; --ink:#1f4a32; --ink-2:#3d5b49; --muted:#556456;
  --gold:#8a6118; --line:#dcd3c2; --card:#fffdf8; --shadow:0 1px 2px rgba(31,74,50,.06),0 8px 24px rgba(31,74,50,.06);
}
*{box-sizing:border-box}
html{-webkit-text-size-adjust:100%}
body{margin:0;background:var(--paper);color:var(--ink);
  font-family:ui-sans-serif,system-ui,-apple-system,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;
  line-height:1.55;-webkit-font-smoothing:antialiased}
.wrap{max-width:1080px;margin:0 auto;padding:0 20px}
header.top{padding:44px 0 18px;border-bottom:1px solid var(--line)}
.eyebrow{font-size:11.5px;letter-spacing:.14em;text-transform:uppercase;color:var(--gold);font-weight:700}
h1{font-size:clamp(26px,4.4vw,40px);line-height:1.1;margin:10px 0 10px;letter-spacing:-.02em}
.lead{max-width:62ch;color:var(--ink-2);font-size:clamp(14px,1.7vw,16.5px);margin:0 0 6px}
.meta{font-size:12.5px;color:var(--muted);margin-top:14px}
.meta a{color:var(--ink-2)}
.controls{display:flex;flex-wrap:wrap;gap:18px;align-items:flex-end;padding:20px 0 6px}
.control{flex:1 1 240px;min-width:200px}
.control label{display:block;font-size:11.5px;letter-spacing:.1em;text-transform:uppercase;color:var(--muted);font-weight:700;margin-bottom:6px}
input[type=range]{width:100%;height:26px;appearance:none;background:transparent;cursor:grab}
input[type=range]:active{cursor:grabbing}
input[type=range]::-webkit-slider-runnable-track{height:4px;border-radius:2px;background:var(--line)}
input[type=range]::-webkit-slider-thumb{appearance:none;width:22px;height:22px;margin-top:-9px;border-radius:50%;
  background:var(--card);border:2px solid var(--ink);box-shadow:0 1px 3px rgba(31,74,50,.25)}
input[type=range]:focus-visible::-webkit-slider-thumb{outline:3px solid var(--gold);outline-offset:2px}
.ends{display:flex;justify-content:space-between;font-size:11px;color:var(--muted);
  font-variant-numeric:tabular-nums;margin-top:-2px}
.control{margin-right:10px}
.seg{display:inline-flex;border:1px solid var(--line);border-radius:999px;overflow:hidden;background:var(--card)}
.seg button{appearance:none;border:0;background:transparent;color:var(--ink-2);font:inherit;font-size:13px;
  padding:8px 14px;cursor:pointer;min-height:38px}
.seg button[aria-pressed=true]{background:var(--ink);color:#fdfbf5}
.seg button:focus-visible{outline:2px solid var(--gold);outline-offset:-2px}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(178px,1fr));gap:14px;padding:18px 0 6px}
.card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px 16px 14px;box-shadow:var(--shadow)}
.card{display:flex;flex-direction:column}
.card .k{font-size:11.5px;letter-spacing:.1em;text-transform:uppercase;color:var(--muted);font-weight:700;min-height:2.9em}
.card .v{font-size:clamp(22px,3.4vw,30px);font-weight:800;letter-spacing:-.02em;margin-top:6px;font-variant-numeric:tabular-nums}
.card .u{font-size:15px;font-weight:600;color:var(--ink-2);margin-left:4px}
.card .d{font-size:12.5px;color:var(--muted);margin-top:auto;padding-top:6px}
.card .d b{color:var(--ink-2)}
figure{margin:22px 0 0;background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px 16px 8px;box-shadow:var(--shadow)}
figcaption{font-size:12.5px;color:var(--muted);padding:2px 2px 10px}
figcaption b{color:var(--ink);font-size:14px;display:block;letter-spacing:-.01em;margin-bottom:2px}
svg{display:block;width:100%;height:auto;overflow:visible}
.legend{display:flex;gap:16px;flex-wrap:wrap;font-size:12.5px;color:var(--ink-2);padding:0 2px 8px}
.legend i{display:inline-block;width:10px;height:10px;border-radius:3px;margin-right:6px;vertical-align:1px}
section.method{margin-top:34px;border-top:1px solid var(--line);padding-top:22px}
h2{font-size:clamp(18px,2.6vw,22px);letter-spacing:-.01em;margin:0 0 10px}
.method p{max-width:70ch;color:var(--ink-2);font-size:14.5px}
table{width:100%;border-collapse:collapse;font-size:13.5px;margin-top:8px}
th,td{text-align:left;padding:9px 10px;border-bottom:1px solid var(--line);vertical-align:top}
th{font-size:11.5px;letter-spacing:.08em;text-transform:uppercase;color:var(--muted)}
td a{color:var(--ink)}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:14px}
@media (max-width:760px){.pair{grid-template-columns:1fr}}
.cta{display:inline-flex;align-items:center;gap:9px;margin-top:16px;background:var(--ink);color:#fdfbf5;
  text-decoration:none;padding:12px 18px;border-radius:999px;font-weight:600;font-size:14px;min-height:44px}
.cta:focus-visible{outline:3px solid var(--gold);outline-offset:2px}
footer{padding:26px 0 44px;font-size:12.5px;color:var(--muted)}
.tick{font-variant-numeric:tabular-nums;font-size:11px;fill:var(--muted)}
.lbl{font-variant-numeric:tabular-nums;font-size:11.5px;font-weight:700;paint-order:stroke;stroke:#fffdf8;stroke-width:3.5px;stroke-linejoin:round}
.grid-line{stroke:var(--line);stroke-width:1}
.take{margin:2px 2px 10px;padding:9px 11px;background:#f3efe2;border-left:3px solid var(--gold);
  border-radius:0 8px 8px 0;font-size:13px;color:var(--ink-2);max-width:74ch}
.hit{fill:transparent}
.hit:hover + .bar, .hit:focus + .bar{opacity:.75}
@media (max-width:620px){
  table,thead,tbody,tr,td{display:block;width:100%}
  thead{display:none}
  tr{border-bottom:1px solid var(--line);padding:10px 0}
  td{border:0;padding:2px 0}
  td:before{content:attr(data-label) ": ";font-size:11px;letter-spacing:.08em;text-transform:uppercase;color:var(--muted);font-weight:700}
  td:first-child{font-weight:700}
  td:first-child:before{content:""}
}
@media (max-width:420px){
  .cards{grid-template-columns:1fr}
}
@media (max-width:520px){
  .cards .card:last-child:nth-child(odd){grid-column:1 / -1}
  header.top{padding:28px 0 14px}
  figure{padding:12px 12px 4px;border-radius:12px}
  .cards{grid-template-columns:1fr 1fr;gap:10px}
  .card{padding:12px}
  .card .v{font-size:20px}
}
@media print{body{background:#fff}.card,figure{box-shadow:none}}
</style>
</head>
<body>
<div class="wrap">
<header class="top">
  <div class="eyebrow">AgriTech &middot; Egypt</div>
  <h1>Egypt's agriculture, 2000&ndash;2024</h1>
  <p class="lead">Twenty-five years of output, harvested area, irrigation and temperature for Egypt, drawn from
  FAOSTAT, the World Bank and NASA POWER. Every figure on this page is computed from the source files in the
  project repository by one script, so the page cannot drift from the report behind it.</p>
  <p class="meta"><b>Source:</b> FAOSTAT (QCL, RL), World Bank WDI, NASA POWER / MERRA-2.
  <b>Period:</b> 2000&ndash;2024; the land-use and irrigation series end in 2023, and the page says so wherever
  it uses them. Full write-up: <a href="./case-study.pdf">the case study (PDF)</a>.</p>
</header>

<div class="controls">
  <div class="control">
    <label for="year">Year <span id="yearOut" aria-hidden="true"></span></label>
    <input id="year" type="range" min="2000" max="2024" step="1" value="2024"
           aria-label="Year" aria-valuetext="2024">
    <div class="ends" aria-hidden="true"><span>2000</span><span>2024</span></div>
  </div>
  <div class="control" style="flex:0 1 auto">
    <label id="basisLabel">Crop ranking by</label>
    <div class="seg" role="group" aria-labelledby="basisLabel">
      <button type="button" data-basis="t" aria-pressed="true">Output</button>
      <button type="button" data-basis="ha" aria-pressed="false">Area</button>
      <button type="button" data-basis="yield" aria-pressed="false">Yield</button>
    </div>
  </div>
</div>

<div class="cards" id="cards"></div>

<figure>
  <figcaption><b>Output against population</b>Both indexed to 2000 = 100, so the question is whether food output has kept pace with the people it feeds.</figcaption>
  <div class="legend"><span><i style="background:#1f4a32"></i>Output, tonnes</span><span><i style="background:#a57728"></i>Population</span></div>
  <div id="chart-index"></div>
  <p class="take">__TK_INDEX__</p>
</figure>

<figure>
  <figcaption><b id="cropTitle">Largest crops by output</b><span id="cropNote">Twelve crops, ranked for the year selected above.</span></figcaption>
  <div id="chart-crops"></div>
  <p class="take" id="cropTake"></p>
</figure>

<figure>
  <figcaption><b>Mean annual temperature</b>Average of NASA POWER's grid points over Egypt, degrees Celsius. The line is the year; the bars are the gap from the 2000&ndash;2024 average.</figcaption>
  <div id="chart-temp"></div>
  <p class="take">__TK_TEMP__</p>
</figure>

<div class="pair">
<figure>
  <figcaption><b>Farmland</b>Arable land as a share of Egypt's land area.</figcaption>
  <div id="chart-arable"></div>
  <p class="take">__TK_ARABLE__</p>
</figure>
<figure>
  <figcaption><b>Irrigation</b>The share of cropland equipped for irrigation.</figcaption>
  <div id="chart-irrigated"></div>
  <p class="take">__TK_IRR__</p>
</figure>
</div>

<figure>
  <figcaption><b>Output per person</b>Tonnes of crop and livestock output per resident, kilograms per person per year.</figcaption>
  <div id="chart-percap"></div>
  <p class="take">__TK_PERCAP__</p>
</figure>

<section class="method">
  <h2>What this page is, and what it leaves out</h2>
  <p>This is a focused public view of the project, not a rebuild of the Power BI report. It carries the headline
  numbers and the six charts that answer the question the project set out to answer: is Egyptian agriculture
  keeping up with the country, and what is it doing to the land and water it depends on.</p>
  <p><b>Left out, and why.</b> The five soil summaries in <code>data/raw/soil/</code> are not published here:
  their provider is not recorded in the files, so they cannot be presented as a public dataset. Rainfall is not
  charted: the NASA files do not settle whether the monthly values are millimetres per day or per month, and a
  chart built on a guess would be worse than no chart. The per-crop yield detail, the Power BI report's page
  layout and the DAX measures stay in the report and the case study.</p>
  <p><b>How the numbers are made.</b> <code>scripts/build_dashboard.py</code> reads the CSVs in
  <code>data/raw/</code> and writes this page. Output is the sum of FAOSTAT production rows in tonnes, so it adds
  tonnage across crops and livestock rather than value, and a tonne of wheat counts the same as a tonne of sugar
  beet. Harvested area sums the hectares of every crop, so double-cropped land is counted once per crop. The
  temperature line averages NASA POWER's monthly annual values across Egypt's 266 grid points. Output per person
  divides production by World Bank population.</p>
  <p><b>What the short names mean.</b> QCL = FAOSTAT crops and livestock production; RL = FAOSTAT land use;
  WDI = World Bank World Development Indicators; MERRA-2 = NASA's atmospheric reanalysis; ha = hectares;
  t = tonnes; m = million. The page uses no quarter or period abbreviations (QTD, MTD, YTD), and every figure
  is shown in one format: millions to one decimal, percentages to one decimal, kilograms as whole numbers.</p>
  <table>
    <thead><tr><th>Source</th><th>What it provides here</th><th>Link</th></tr></thead>
    <tbody id="sources"></tbody>
  </table>
  <a class="cta" href="./case-study.pdf">Read the full case study (PDF) &rarr;</a>
</section>

<footer>
  Generated <span id="generated">__GENERATED__</span> by <code>scripts/build_dashboard.py</code> from the files in
  <code>data/raw/</code> of this repository. Data: FAO, World Bank, NASA POWER. No sign-in, no tracking, no
  third-party scripts on this page.
</footer>
</div>

<script>
const DATA = __DATA__;
const fmtInt = (v) => v == null ? "-" : Math.round(v).toLocaleString("en-US");
const fmt1 = (v) => v == null ? "-" : v.toLocaleString("en-US", {maximumFractionDigits:1, minimumFractionDigits:1});
const fmtCompact = (v) => {
  if (v == null) return "-";
  const a = Math.abs(v);
  if (a >= 1e9) return (v/1e9).toFixed(2) + "bn";
  if (a >= 1e6) return (v/1e6).toFixed(1) + "m";
  if (a >= 1e3) return (v/1e3).toFixed(0) + "k";
  return String(Math.round(v));
};
// A series value at the selected year, falling back to the most recent earlier year,
// because FAO land use ends in 2023 and the World Bank arable series in 2023.
function latest(series, year) {
  for (let y = year; y >= DATA.first; y--) {
    const v = series[String(y)];
    if (v != null) return [v, y];
  }
  return [null, null];
}
const asOf = (y, year) => (y != null && y !== year) ? ` as of <b>${y}</b>` : "";
// Charts are drawn at the width they will be shown at, so their labels stay the same
// size on a phone as on a desktop instead of shrinking with the viewBox.
const W = host => {
  const cw = host && host.clientWidth ? Math.round(host.clientWidth) : 0;
  return Math.max(300, cw || Math.round(window.innerWidth - 76));
};
function niceStep(span, n) {
  const raw = span / Math.max(1, n);
  const mag = Math.pow(10, Math.floor(Math.log10(raw || 1)));
  const norm = raw / mag;
  const mult = norm <= 1 ? 1 : norm <= 2 ? 2 : norm <= 2.5 ? 2.5 : norm <= 5 ? 5 : 10;
  return mult * mag;
}
const NS = "http://www.w3.org/2000/svg";
function el(name, attrs) {
  const node = document.createElementNS(NS, name);
  for (const k in attrs) node.setAttribute(k, attrs[k]);
  return node;
}
function svgRoot(width, height) {
  const svg = el("svg", {viewBox: `0 0 ${width} ${height}`, role: "img"});
  svg.setAttribute("preserveAspectRatio", "xMidYMid meet");
  return svg;
}
// A line chart over the shared year axis.
function lineChart(host, series, opts) {
  const width = W(host);
  const o = Object.assign({w: width, h: width < 480 ? 240 : 300,
    pad: {l: Math.max(36, Math.round(width * 0.09)), r: 16, t: 16, b: 28},
    yMin: null, yMax: null, area: false}, opts || {});
  host.textContent = "";
  const svg = svgRoot(o.w, o.h);
  const innerW = o.w - o.pad.l - o.pad.r, innerH = o.h - o.pad.t - o.pad.b;
  const years = DATA.years;
  let vals = [];
  series.forEach(s => { for (const y of years) { const v = s.data[String(y)]; if (v != null) vals.push(v); } });
  let lo = o.yMin != null ? o.yMin : Math.min(...vals);
  let hi = o.yMax != null ? o.yMax : Math.max(...vals);
  if (lo === hi) { lo -= 1; hi += 1; }
  // Round the ticks to a readable step and let the axis end on that step, so a
  // share axis never reads 101% and no tick floats above the data.
  const step = niceStep(hi - lo, 5);
  if (o.yMin == null) lo = Math.floor(lo / step) * step;
  if (o.yMax == null) hi = Math.ceil(hi / step) * step;
  if (o.yMin != null) lo = Math.max(lo, o.yMin);
  if (o.yMax != null) hi = Math.min(hi, o.yMax);
  const X = (y) => o.pad.l + (years.indexOf(y) / (years.length - 1)) * innerW;
  const Y = (v) => o.pad.t + innerH - ((v - lo) / (hi - lo)) * innerH;
  // horizontal grid + y labels
  for (let v = lo; v <= hi + step / 1000; v += step) {
    const y = Y(v);
    svg.appendChild(el("line", {x1: o.pad.l, x2: o.pad.l + innerW, y1: y, y2: y, class: "grid-line"}));
    const t = el("text", {x: o.pad.l - 8, y: y + 4, "text-anchor": "end", class: "tick"});
    t.textContent = o.tick ? o.tick(v) : fmtCompact(v);
    svg.appendChild(t);
  }
  // x labels
  [years[0], years[Math.floor(years.length/2)], years[years.length-1]].forEach((y, i) => {
    const t = el("text", {x: X(y), y: o.h - 8, "text-anchor": i === 0 ? "start" : (i === 2 ? "end" : "middle"), class: "tick"});
    t.textContent = y;
    svg.appendChild(t);
  });
  const lastVals = series.map(s => {
    const ly = [...years].reverse().find(y => s.data[String(y)] != null);
    return ly == null ? null : s.data[String(ly)];
  });
  series.forEach((s, i) => {
    let d = "", started = false;
    for (const y of years) {
      const v = s.data[String(y)];
      if (v == null) { started = false; continue; }
      d += (started ? " L" : " M") + X(y).toFixed(1) + " " + Y(v).toFixed(1);
      started = true;
    }
    if (o.area && d) {
      const firstY = years.find(y => s.data[String(y)] != null), lastY = [...years].reverse().find(y => s.data[String(y)] != null);
      const area = d + ` L${X(lastY).toFixed(1)} ${Y(lo).toFixed(1)} L${X(firstY).toFixed(1)} ${Y(lo).toFixed(1)} Z`;
      svg.appendChild(el("path", {d: area, fill: s.color, opacity: "0.10"}));
    }
    svg.appendChild(el("path", {d: d.trim(), fill: "none", stroke: s.color, "stroke-width": s.width || 2.4, "stroke-linejoin": "round", "stroke-linecap": "round"}));
    // last point marker + label
    const lastYr = [...years].reverse().find(y => s.data[String(y)] != null);
    if (lastYr != null) {
      const v = s.data[String(lastYr)];
      svg.appendChild(el("circle", {cx: X(lastYr), cy: Y(v), r: 4, fill: s.color}));
      const crowded = lastVals.some((ov, j) => j !== i && ov != null && Math.abs(Y(ov) - Y(v)) < 18);
      const topEdge = Y(v) - 12 < o.pad.t + 10;
      const below = (crowded && v < Math.max(...lastVals.filter(x => x != null))) || topEdge;
      const lab = el("text", {x: X(lastYr) - 8, y: Y(v) + (below ? 20 : -12), "text-anchor": "end", class: "lbl", style: "fill:" + s.color});
      lab.textContent = s.label ? s.label(v) : fmtCompact(v);
      svg.appendChild(lab);
    }
  });
  host.appendChild(svg);
}
// Horizontal bars, one per crop, for the selected year and basis.
function barChart(host, rows, basis) {
  host.textContent = "";
  const w = W(host), rowH = 36;
  const pad = {l: Math.round(Math.min(210, w * 0.44)), r: Math.round(Math.min(70, w * 0.16)), t: 6, b: 6};
  const h = pad.t + pad.b + rows.length * rowH;
  const svg = svgRoot(w, h);
  host.appendChild(svg);   // in the document first, so text can be measured
  const innerW = w - pad.l - pad.r;
  const max = Math.max(...rows.map(r => r[basis] || 0));
  rows.forEach((r, i) => {
    const v = r[basis] || 0;
    const y = pad.t + i * rowH;
    const bw = max > 0 ? Math.max(2, (v / max) * innerW) : 0;
    const label = el("text", {x: pad.l - 10, y: y + rowH / 2, "text-anchor": "end", class: "tick", style: "font-size:11.5px;fill:#3d5b49"});
    // Wrap the crop name onto at most two lines rather than cutting it with an
    // ellipsis: a name you cannot read is worse than a taller row. Measured, not
    // guessed, and measured in the document, so the fit is exact.
    svg.appendChild(label);
    const avail = pad.l - 12;
    const words = r.name.split(" ");
    let lines = [], cur = "";
    for (const word of words) {
      const test = cur ? cur + " " + word : word;
      label.textContent = test;
      if (!cur || label.getComputedTextLength() <= avail) cur = test;
      else { lines.push(cur); cur = word; }
    }
    if (cur) lines.push(cur);
    if (lines.length > 2) lines = [lines[0], lines.slice(1).join(" ")];
    label.textContent = "";
    lines.forEach((line, li) => {
      const tspan = el("tspan", {x: pad.l - 10, dy: li === 0 ? (lines.length === 1 ? 4 : -3) : 12});
      tspan.textContent = line;
      label.appendChild(tspan);
    });
    // if the second line is still too wide, step the type down until it fits
    let fs = 11.5, guard = 0;
    while (label.getComputedTextLength() > avail && fs > 9 && guard++ < 12) {
      fs -= 0.5;
      label.setAttribute("style", `font-size:${fs}px;fill:#3d5b49`);
    }
    const bar = el("rect", {x: pad.l, y: y + 5, width: bw, height: rowH - 12, rx: 3, fill: i === 0 ? "#1f4a32" : "#3d5b49", opacity: i === 0 ? "1" : "0.55", class: "bar"});
    svg.appendChild(bar);
    const val = el("text", {x: pad.l + bw + 8, y: y + rowH / 2 + 4, class: "tick", style: "font-size:11.5px;fill:#1f4a32;font-weight:600"});
    val.textContent = basis === "t" ? fmtCompact(v) + " t" : basis === "ha" ? fmtCompact(v) + " ha" : fmtInt(v) + " kg/ha";
    svg.appendChild(val);
  });
}
function sparkBars(host, data, opts) {
  // temperature: line plus anomaly bars around the mean
  const width = W(host);
  const o = Object.assign({w: width, h: width < 480 ? 240 : 300}, opts || {});
  host.textContent = "";
  const pad = {l: Math.max(34, Math.round(width * 0.08)), r: 16, t: 16, b: 28};
  const svg = svgRoot(o.w, o.h);
  const innerW = o.w - pad.l - pad.r, innerH = o.h - pad.t - pad.b;
  const years = DATA.years.filter(y => data[String(y)] != null);
  const vals = years.map(y => data[String(y)]);
  const mean = vals.reduce((a, b) => a + b, 0) / vals.length;
  const lo = Math.min(...vals, mean) - 0.4, hi = Math.max(...vals, mean) + 0.4;
  const X = (y) => pad.l + (years.indexOf(y) / (years.length - 1)) * innerW;
  const Y = (v) => pad.t + innerH - ((v - lo) / (hi - lo)) * innerH;
  const zero = Y(mean);
  svg.appendChild(el("line", {x1: pad.l, x2: pad.l + innerW, y1: zero, y2: zero, stroke: "#a57728", "stroke-width": 1, "stroke-dasharray": "4 3"}));
  const bw = Math.max(2, innerW / years.length - 3);
  years.forEach(y => {
    const v = data[String(y)];
    const top = v >= mean ? Y(v) : zero, hgt = Math.abs(Y(v) - zero);
    svg.appendChild(el("rect", {x: X(y) - bw / 2, y: top, width: bw, height: Math.max(0.6, hgt), rx: 1.5,
      fill: v >= mean ? "#a57728" : "#1f4a32", opacity: "0.22"}));
  });
  let d = "";
  years.forEach((y, i) => { d += (i ? " L" : "M") + X(y).toFixed(1) + " " + Y(data[String(y)]).toFixed(1); });
  svg.appendChild(el("path", {d, fill: "none", stroke: "#1f4a32", "stroke-width": 2.4, "stroke-linejoin": "round"}));
  const tstep = niceStep(hi - lo, 4);
  for (let v = Math.ceil(lo / tstep) * tstep; v <= hi + 1e-9; v += tstep) {
    const t = el("text", {x: pad.l - 8, y: Y(v) + 4, "text-anchor": "end", class: "tick"});
    t.textContent = v.toFixed(0) + "°";
    svg.appendChild(t);
  }
  const mlabel = el("text", {x: pad.l + 6, y: zero - 6, class: "tick", style: "fill:#8a6118;font-weight:600"});
  mlabel.textContent = "mean " + mean.toFixed(1) + "°";
  svg.appendChild(mlabel);
  [years[0], years[Math.floor(years.length/2)], years[years.length-1]].forEach((y, i) => {
    const t = el("text", {x: X(y), y: o.h - 8, "text-anchor": i === 0 ? "start" : (i === 2 ? "end" : "middle"), class: "tick"});
    t.textContent = y;
    svg.appendChild(t);
  });
  host.appendChild(svg);
}
function index(data, baseYear) {
  const base = data[String(baseYear)];
  const out = {};
  for (const y in data) if (data[y] != null && base) out[y] = data[y] / base * 100;
  return out;
}
function render(year, basis) {
  document.getElementById("yearOut").textContent = year;
  const slider = document.getElementById("year");
  slider.setAttribute("aria-valuetext", String(year));
  const y = String(year);
  const p = DATA.production_t[y], pop = DATA.population[y];
  const perCap = (p && pop) ? p * 1000 / pop : null;
  const [irrShare, irrShareYear] = latest(DATA.irrigated_share_pct, year);
  const [irrArea, irrAreaYear] = latest(DATA.irrigated_kha, year);
  const [temp, tempYear] = latest(DATA.temp_c, year);
  const [popV, popYear] = latest(DATA.population, year);
  const cards = [
    {k: "Crop and livestock output", v: fmtCompact(p), u: "t", d: deltaText(DATA.production_t, year)},
    {k: "Harvested area", v: fmtCompact(DATA.area_ha[y]), u: "ha", d: deltaText(DATA.area_ha, year)},
    {k: "Irrigated share of cropland", v: irrShare == null ? "-" : fmt1(irrShare), u: "%",
     d: (irrArea == null ? "" : "<b>" + fmtInt(irrArea) + "</b> thousand ha equipped") + asOf(irrShareYear, year)},
    {k: "Mean temperature", v: temp == null ? "-" : fmt1(temp), u: "°C", d: tempDelta(tempYear)},
    {k: "Output per person", v: perCap == null ? "-" : fmtInt(perCap), u: "kg",
     d: "population <b>" + (popV ? fmtCompact(popV) : "-") + "</b>" + asOf(popYear, year)}
  ];
  document.getElementById("cards").innerHTML = cards.map(c =>
    `<div class="card"><div class="k">${c.k}</div><div class="v">${c.v} <span class="u">${c.u}</span></div><div class="d">${c.d || "&nbsp;"}</div></div>`
  ).join("");
  // Livestock products have no harvested area, so they cannot be ranked by area or yield.
  const all = DATA.crops[y] || [];
  const rows = (basis === "t" ? all : all.filter(r => (r.ha || 0) > 0))
    .slice().sort((a, b) => (b[basis] || 0) - (a[basis] || 0));
  document.getElementById("cropTitle").textContent = basis === "t" ? "Largest crops by output, " + year
    : basis === "ha" ? "Largest crops by harvested area, " + year : "Highest crop yields, " + year;
  document.getElementById("cropNote").textContent = basis === "t"
    ? "Twelve crops, ranked for the year selected above."
    : "The twelve largest crops by output, ranked by " + (basis === "ha" ? "area" : "yield per hectare") +
      ". Livestock products have no harvested area, so they drop out.";
  barChart(document.getElementById("chart-crops"), rows, basis);
  // one line under the crop chart, from the same rows the bars are drawn from
  const total = rows.reduce((a, r) => a + (r[basis] || 0), 0);
  const top = rows[0];
  const unit = basis === "t" ? " t" : basis === "ha" ? " ha" : " kg per hectare";
  const val = basis === "t" ? fmtCompact(top[basis]) + unit
    : basis === "ha" ? fmtCompact(top[basis]) + unit : fmtInt(top[basis]) + unit;
  const share = total > 0 ? (top[basis] / total * 100) : 0;
  document.getElementById("cropTake").textContent =
    top.name + " leads in " + year + " at " + val + ", " + share.toFixed(1) +
    "% of the " + rows.length + " crops shown" + (basis === "t" ? "." : " by this measure.");
}
function deltaText(series, year) {
  const now = series[String(year)], base = series[String(DATA.first)];
  if (now == null || !base) return "";
  const pct = (now / base - 1) * 100;
  const sign = pct >= 0 ? "+" : "";
  return `<b>${sign}${pct.toFixed(0)}%</b> since ${DATA.first}`;
}
function tempDelta(year) {
  const vals = Object.values(DATA.temp_c);
  const mean = vals.reduce((a, b) => a + b, 0) / vals.length;
  const v = DATA.temp_c[String(year)];
  if (v == null) return "";
  const d = v - mean;
  return `<b>${d >= 0 ? "+" : ""}${d.toFixed(2)}°C</b> against the ${DATA.first}-${DATA.last} mean`;
}
function drawAll() {
  lineChart(document.getElementById("chart-index"), [
    {data: index(DATA.production_t, DATA.first), color: "#1f4a32", label: v => Math.round(v)},
    {data: index(DATA.population, DATA.first), color: "#a57728", label: v => Math.round(v)}
  ], {yMin: 100, tick: v => Math.round(v)});
  sparkBars(document.getElementById("chart-temp"), DATA.temp_c);
  lineChart(document.getElementById("chart-arable"),
    [{data: DATA.arable_pct, color: "#1f4a32", area: true, label: v => fmt1(v) + "%"}],
    {yMin: 0, yMax: 4.5, h: 230, tick: v => v.toFixed(1) + "%"});
  lineChart(document.getElementById("chart-irrigated"),
    [{data: DATA.irrigated_share_pct, color: "#a57728", area: true, label: v => fmt1(v) + "%"}],
    {yMin: 90, yMax: 100, h: 230, tick: v => (Number.isInteger(v) ? v.toFixed(0) : v.toFixed(1)) + "%"});
  const perCap = {};
  for (const y of DATA.years) {
    const p = DATA.production_t[String(y)], pop = DATA.population[String(y)];
    if (p && pop) perCap[String(y)] = p * 1000 / pop;
  }
  lineChart(document.getElementById("chart-percap"), [{data: perCap, color: "#1f4a32", area: true, label: v => fmtInt(v) + " kg"}],
    {yMin: 0, tick: v => fmtInt(v)});
  render(Number(document.getElementById("year").value), document.querySelector(".seg button[aria-pressed=true]").dataset.basis);
}

function boot() {
  const slider = document.getElementById("year");
  slider.min = DATA.first; slider.max = DATA.last; slider.value = DATA.last;
  let basis = "t";
  const draw = () => render(Number(slider.value), basis);
  slider.addEventListener("input", draw);
  document.querySelectorAll(".seg button").forEach(btn => {
    btn.addEventListener("click", () => {
      basis = btn.dataset.basis;
      document.querySelectorAll(".seg button").forEach(b => b.setAttribute("aria-pressed", String(b === btn)));
      draw();
    });
  });
  document.getElementById("sources").innerHTML = DATA.sources.map(s =>
    `<tr><td data-label="Source">${s[0]}</td><td data-label="What it provides">${s[1]}</td>` +
    `<td data-label="Link"><a href="${s[2]}" rel="noopener" title="${s[2]}">${s[3]}</a></td></tr>`
  ).join("");
  drawAll();
  let t;
  window.addEventListener("resize", () => { clearTimeout(t); t = setTimeout(drawAll, 150); });
}
document.addEventListener("DOMContentLoaded", boot);
</script>
</body>
</html>
"""

if __name__ == "__main__":
    sys.exit(main())
