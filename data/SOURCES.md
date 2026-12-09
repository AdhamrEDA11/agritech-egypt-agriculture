# Data sources

Thirteen files in `data/raw/`, as downloaded. Twelve are public data. The five soil summaries are the exception: their provider is not recorded anywhere in the files, so they are included for traceability and flagged below rather than presented as a verified public dataset.

`docs/data-model.md` explains how each file becomes a table.

## 1. FAOSTAT, crops and livestock products

| | |
| --- | --- |
| File | `data/raw/faostat_crops_livestock_egypt.csv` |
| Rows | 22,568 |
| Years | 1961-2024 as delivered; 2000-2024 used |
| Publisher | FAO, FAOSTAT bulk download, domain QCL (Crops and livestock products), normalized CSV, filtered to Egypt (M49 area 818) |
| Link | https://www.fao.org/faostat/en/#data/QCL |

Elements used: 5312 Area harvested (ha), 5412 Yield (kg/ha), 5510 Production (t).

The download also contains elements 5111 and 5114. Profiling them showed they count stocks, not irrigated and rainfed area, so they are excluded during cleaning. That decision is the reason the crop facts hold three measures instead of five.

Used for: production, harvested area and yield trends, the 78 crops tracked, crop ranking, yield cards.

## 2. FAOSTAT, land use

| | |
| --- | --- |
| File | `data/raw/faostat_irrigated_land_egypt.csv` |
| Rows | 53 |
| Years | 2000-2023 |
| Link | https://www.fao.org/faostat/en/#data/RL |

Elements: Area (1000 ha) and Share in Cropland (%). Items: Land area equipped for irrigation, Land area actually irrigated.

Coverage differs by item: equipped for irrigation has 24 years (2000-2023), actually irrigated only 5 (2019-2023). Utilisation and the gap are available for 2019-2023 only.

Used for: irrigation utilisation, the equipped-versus-actually-irrigated gap, cropland share.

## 3. NASA POWER / MERRA-2, monthly rainfall and temperature

| | |
| --- | --- |
| Files | `data/raw/nasa_merra2_rainfall_monthly.csv`, `data/raw/nasa_merra2_temperature_monthly.csv` |
| Rows | 6,650 data rows each (266 grid points x 25 years) |
| Years | 2000-2024 |
| Parameters | `PRECTOTCORR_SUM` (labelled mm/day in the file header; see the note below), `T2M` (degrees C at 2 m) |
| Link | https://power.larc.nasa.gov/data-access-viewer/ |

Monthly values for Egypt's grid points, downloaded from the NASA POWER Data Access Viewer. The file header records `-999` as the missing-value flag. The download is wide, one column per month; the tables loaded into SQL Server store it long, one row per grid point per month.

Rainfall units are not settled by the files. The header says `mm/day`, but the values behave as monthly millimetres: each row's `ANN` column is the sum of its 12 monthly columns (about 32 mm a year averaged over the grid: 2000-2024 mean 31.87 mm, 2024 30.75 mm), which does not fit daily rates. The model treats the monthly values as mm per month and multiplies the monthly mean by 12 for an annual figure. The original NASA POWER request (parameter list and units options) is not in the repo, so this is inferred, not confirmed.

Used for: rainfall and temperature trends, seasonality by month, anomalies against the 2000-2024 mean, the agriculture map.

## 4. World Bank, World Development Indicators

Four indicators, each downloaded as the standard WDI CSV for all countries and then filtered to Egypt.

| Indicator | Code | File | Coverage | Egypt value |
| --- | --- | --- | --- | --- |
| Arable land (% of land area) | AG.LND.ARBL.ZS | `data/raw/world_bank/wb_arable_land_pct.csv` | 1961-2023 | 3.12% (2023) |
| Fertilizer consumption (kg per hectare of arable land) | AG.CON.FERT.ZS | `data/raw/world_bank/wb_fertilizer_consumption.csv` | 1961-2023 | 532.77 kg/ha (2023) |
| Population, total | SP.POP.TOTL | `data/raw/world_bank/wb_population_total.csv` | 1960-2024 | 116,538,258 (2024) |
| CO2 emissions from agriculture (Mt CO2e) | EN.GHG.CO2.AG.MT.CE.AR5 | `data/raw/world_bank/wb_co2_agriculture_mtco2e.csv` | 1970-2024 | 2.52 Mt (2024) |

Indicator pages: https://data.worldbank.org/indicator/AG.LND.ARBL.ZS, https://data.worldbank.org/indicator/AG.CON.FERT.ZS, https://data.worldbank.org/indicator/SP.POP.TOTL, https://data.worldbank.org/indicator/EN.GHG.CO2.AG.MT.CE.AR5

The codes above are the ones written in each file's own `Indicator Code` column. WDI downloads are wide as well, one column per year; the SQL tables hold them long as `Country_Name, Country_Code, Indicator_Name, Year, value`.

The World Bank country metadata file (`Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826`) supplied Egypt's region and income group for `Dim_Country`.

That metadata download was not committed. `data/raw/world_bank/wb_country_metadata_egypt.csv` stands in for it: Egypt's row only, with country name, code, region and income group, rebuilt from the World Bank country API on 9 December 2026 (`https://api.worldbank.org/v2/country/EGY?format=json`). It is the one file in `data/raw/` that is not a download, and `scripts/reshape_raw.py` loads it as the ninth landing table. The original file covered every country; only Egypt is used.

Used for: population growth, output per person, arable land, fertilizer intensity, agricultural emissions.

## 5. Soil property summaries

| | |
| --- | --- |
| Files | `data/raw/soil/carbon_egypt_sd2_summary.csv`, `Nitrogen_egypt_sd2_summary.csv`, `PH_egypt_sd2_summary.csv`, `potassium_egypt_sd2_summary.csv`, `Texture_egypt_sd2_summary.csv` |
| Rows | one row each, with mean, min, max and standard deviation |

Provider not recorded. The files arrived inside the project's dataset folder with no source note, no units and no date, and the pH summary runs 58 to 89 with a mean of 72.82, which is not a pH scale. The report's soil page divides that mean by ten to show 7.28, which is the only place in the project where a value is rescaled; the file itself is untouched. They are in the repo because the soil page is built on them, but treat them as summary values as delivered, not as a citable public dataset. A production version of this project would replace them with SoilGrids (ISRIC) or FAOSTAT's soil nutrient budget domain, both of which publish documented units.

## Licences and attribution

- FAOSTAT: FAO terms of use, https://www.fao.org/contact-us/terms/en/. FAO publishes its statistical databases under CC BY 4.0; credit FAO.
- World Bank: CC BY 4.0, https://datacatalog.worldbank.org/public-licenses
- NASA POWER: free and open, with acknowledgement of NASA POWER / MERRA-2 requested, https://power.larc.nasa.gov/docs/services/api/
- Soil summaries: unknown, see above.

The Power BI file that consumes this model is not in the repo. It is a 13.4 MB `.pbix` kept in the project's Drive folder; the DAX it runs is exported in `dax/`.
