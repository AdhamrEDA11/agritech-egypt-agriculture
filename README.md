[![The cover of the AgriTech case study](images/00-cover.png)](docs/case-study.pdf)

**[Read the case study (PDF)](docs/case-study.pdf)** · 12 pages, with the model, the numbers and the limits

# AgriTech

Twenty-five years of Egyptian agriculture in one view: eight public source files from three providers plus five soil summaries, profiled and cleaned in SQL Server, modelled into a nine-table star schema, and reported as a seven-page interactive Power BI report.

Built as a team project on the DEPI (Digital Egypt Pioneers Initiative) data analyst program. This repository collects the project's own files: the SQL scripts, the exported DAX measures, the model diagrams and the dashboard screenshots.

## At a glance

| | |
| --- | --- |
| **Question** | What has actually changed in Egyptian agriculture between 2000 and 2024, and where is the headroom? |
| **Data** | 13 source files from FAOSTAT, the World Bank and NASA MERRA-2: 22,568 FAOSTAT crop and livestock rows, 6,650 data rows in each NASA file |
| **Model** | 9 tables in SQL Server: 4 facts, 4 dimensions and a calendar |
| **Report** | 6 pages in Power BI, with custom DAX for every card, chart and comparison |
| **Answer** | Production rose 51.8% while harvested area rose 28.7% and yield 18.0%, so more land did about three fifths of the work; 586.71K ha of equipped irrigation is unused |

| Production, 2024 | Growth since 2000 (78 crop items) | Average yield | Irrigation utilisation | Crops tracked |
| --- | --- | --- | --- | --- |
| 98.02M tonnes | +51.8% | 16.34 t/ha | 85.38% of equipped land | 78 |

## What is in this repository

```
README.md                    this file
images/00-cover.png          the cover of the case study
data/raw/                    the thirteen source files, as downloaded (four in world_bank/, five in soil/)
data/SOURCES.md              what each file is, where it came from, and its licence
sql/agritech_egypt_full_script.sql   the complete, commented script: profiling, cleaning, model
sql/archive/                 four earlier drafts kept for provenance
dax/                         the measures exported from the Power BI model, by report page (seven files)
docs/data-model.md           the star schema, table by table, with the grain of each fact
docs/case-study.pdf          the written case study (12 pages)
images/                      the six report pages, the Power BI model and the SQL Server diagram
```

The Power BI file itself (13 MB) is not in this repository. It lives in the project's Drive folder; `docs/case-study.pdf` describes how to rebuild the report from the model if you need it.

## The question

Public data on Egypt's crops, irrigation, climate, land and population exists in abundance and in incompatible shapes: long FAOSTAT rows, wide World Bank year columns, wide MERRA-2 month columns. None of it answers a simple question on its own: over 25 years, did Egypt grow more food because it farmed more land, or because it farmed better, and what is still on the table?

The report answers that in six views: production and crops, irrigation and water, climate, sustainability and food security, soil and natural resources, behind one overview.

## The data

| Source | File | Holds | Rows |
| --- | --- | --- | --- |
| FAOSTAT | `faostat_crops_livestock_egypt.csv` | Area harvested, yield and production by crop, Egypt, 2000–2024 | 22,568 |
| FAOSTAT | `faostat_irrigated_land_egypt.csv` | Land equipped for irrigation | 53 |
| NASA MERRA-2 | `nasa_merra2_rainfall_monthly.csv` | Monthly rainfall on the Egypt grid | 6,650 |
| NASA MERRA-2 | `nasa_merra2_temperature_monthly.csv` | Monthly temperature at 2 m on the Egypt grid | 6,650 |
| World Bank | `world_bank/wb_arable_land_pct.csv` | Arable land, % of land area | 63 years |
| World Bank | `world_bank/wb_fertilizer_consumption.csv` | Fertilizer, kg per hectare of arable land | 63 years |
| World Bank | `world_bank/wb_population_total.csv` | Population, total | 65 years |
| World Bank | `world_bank/wb_co2_agriculture_mtco2e.csv` | CO₂ emissions from agriculture, Mt CO₂e | 55 years |
| Soil summaries | `soil/*.csv` | Mean, min, max and standard deviation for organic carbon, nitrogen, pH, potassium and texture | 5 rows |

Indicator codes, download links, licences and the caveats that come with the soil files are in
[`data/SOURCES.md`](data/SOURCES.md).

## How it is built

The full script is [`sql/agritech_egypt_full_script.sql`](sql/agritech_egypt_full_script.sql),
in the order it was run:

1. **Profile before touching anything.** Row counts, distinct values, null rates and data-quality
   flags on every raw table. This caught a real error in the project brief: FAOSTAT element codes
   5111 and 5114 were assumed to be irrigated and rainfed area, but the data shows they are stock
   counts. Irrigation came from the correct FAOSTAT file instead.
2. **Clean each source to one shape.** Egypt only, 2000–2024, typed numeric columns, notes and
   duplicate columns dropped. FAOSTAT is filtered to the three real crop metrics (area harvested,
   yield, production), which takes 22,568 raw rows down to 7,185 clean rows across 140 items.
   The World Bank and NASA downloads arrive wide, one column per year or per month, so they are
   reshaped to long rows before the load; the script starts from the long tables.
3. **Build the dimensions and facts.** `Dim_Item`, `Dim_Year`, `Dim_Country`, `Dim_Location` and a
   `Calendar` table; `Fact_Crops`, `Fact_Irrigated`, `Fact_Country_Year` and `Fact_Climate`, each
   with a stated grain and surrogate keys. `Fact_Crops` pivots three FAOSTAT element rows into
   three measure columns per item-year; `Fact_Climate` resolves a three-letter month to a
   `YearMonthKey` so rainfall and temperature join on one integer.
4. **Validate the whole chain.** One query across all raw, clean and model tables confirms row
   counts and year ranges before the report is built. The script is re-runnable from the top and
   drops and rebuilds every object.

![The SQL Server database diagram](images/08-sql-server-model.png)

The same model in Power BI:

![The Power BI data model](images/07-powerbi-data-model.png)

### The report

Six content pages sit behind a Main landing page and share one navigation bar, one KPI-card layout
and one visual template:

| Page | Question it answers |
| --- | --- |
| [Overview](images/01-overview.png) | What is the overall state of Egypt's agricultural system? |
| [Production & Crops](images/02-production-and-crops.png) | Which crops drive output, and is it area or yield? |
| [Irrigation & Water](images/03-irrigation-and-water.png) | How much equipped irrigation is actually used? |
| [Climate & Agriculture](images/04-climate-and-agriculture.png) | What are rainfall and temperature doing over 25 years? |
| [Sustainability & Food Security](images/05-sustainability-and-food-security.png) | Is output keeping up with the population? |
| [Soil & Natural Resources](images/06-soil-and-natural-resources.png) | What does soil quality mean for farming capacity? |

### The measures

[`dax/`](dax/) holds the measures exported from the model, page by page: overview, production,
yield cards, irrigation, climate, climate anomaly cards and soil, seven files in all. They are the
DAX text as written in the model; only the comments were changed, to short English notes.

Three files that overlapped were removed. `AgriTech_Overview_Measures_Complete.dax` is the last
and most complete version of the overview measures. It contains every measure from the earlier
`measures_overview.dax` and `AgriTech_Overview_Measures_Final.dax` (the Final file only fixed the
`Fact_Irrigated[Area_1000ha]` column name and the irrigation coverage measure), and it already
includes the blank-value fix for fertilizer and arable land that was kept as the separate
`AgriTech_Fix_Fertilizer_Arable_Blank.dax`. Those three were deleted. They are in the git history.

## What the numbers show

- **Production grew 51.8%**, from 64.57M to 98.02M tonnes, while harvested area grew 28.7% and
  average yield grew 18.0%. The 51.8% covers the 78 crop items only; summing every FAOSTAT
  production item, livestock products included, the rise is 46.2%. Both levers moved, and land
  moved more: 28.7% more area times 18.0% more yield is the 51.8% rise, so about three fifths of the growth came from more land and the
  rest from better yields.
- **78 crops are tracked.** Sugar beet (13.88M t), sugar cane (13.31M t) and wheat (9.40M t) lead
  by volume.
- **Irrigation utilisation is 85.38%** of equipped land. The gap between equipped and actually
  irrigated land is **586.71K ha**. FAOSTAT publishes "actually irrigated" only for 2019 to 2023,
  so utilisation and the gap cannot be traced further back; equipped land runs 2000 to 2023.
- **Crop output per person fell** from 884 kg to 841 kg, because population grew 59.5% against
  production's 51.8%.
- **Arable land is 3.12% of land area**, and rainfall was about 30.7 mm in 2024,
  per grid cell. The 25-year mean, 2000 to 2024, is 31.87 mm. The unit is annual millimetres: each
  year's value is the sum of the 12 monthly values (the report computes it as the mean monthly value
  times 12). The file header labels the parameter `mm/day`, which does not fit the magnitudes, and
  the original NASA download request is not in this repository, so the unit is read from the values,
  not confirmed against the source.
- **The rainfall cards differ slightly from the files.** The report's cards show 30.70 mm for 2024
  and a -3.6% anomaly; recomputing from `nasa_merra2_rainfall_monthly.csv` gives 30.75 mm and
  -3.5%. The temperature cards match the files exactly (23.00, 37.06, 9.45, +0.70), so the grid and
  period are the same. The cause of the rainfall gap is not known: the Power BI file is not in this
  repository, so the loaded table cannot be compared with the CSV.

## Reproducing it

1. Create a SQL Server database named `AgriTech`.
2. Bulk load the eight CSVs in `data/raw/` and `data/raw/world_bank/`, reshaped to long rows as
   described above, into tables named as the script expects; the script's profiling section lists
   every table it reads. The World Bank metadata file supplies `Dim_Country`.
3. Run `sql/agritech_egypt_full_script.sql` from the top. It cleans, builds the nine tables and
   prints the validation counts.
4. Open Power BI Desktop, connect to the database, and rebuild the model as
   [`docs/data-model.md`](docs/data-model.md) describes. Paste the measures from `dax/`.

## Limitations

- **One country, one slice.** Egypt only; the model is not built for cross-country comparison.
- **Source coverage is uneven.** FAOSTAT crop rows are annual and complete; the World Bank series
  lag by a year or two, so the latest year in some cards is 2023, not 2024.
- **MERRA-2 is a gridded reanalysis.** Rainfall and temperature are point estimates on a grid,
  not station measurements.
- **The report is a desktop file.** It was built in Power BI Desktop; there is no published
  dataset or scheduled refresh, so the numbers are as of the files in `data/raw/`.
- **Team project.** It was built with a team on the DEPI program; the files here are the project's
  own scripts, measures and screenshots.

## Where the numbers come from

Every figure above is computed from the files in `data/raw/` by the script in `sql/`, and is
visible on the page named beside it.

---

Adham Reda · data analyst · built in SQL Server and Power BI Desktop
