# Data model

Two views of the same model: `images/08-sql-server-model.png` is the SQL Server schema, `images/07-powerbi-data-model.png` is what Power BI sees on top of it.

## Layers

1. **Landing tables.** Eight source tables plus one World Bank metadata table, loaded exactly as delivered: `FAOSTAT_data_en_2-23-2026`, `Irrigated Land_data_en_2-24-2026`, `Rainfall_Monthly_2000_2024`, `Temperature at 2 Meters_2000_2024`, `Arable Land`, `CO₂ Emissions`, `Fertilizer Use`, `Population`, `Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826`.
2. **Staging.** One `clean_` table per source: Egypt only, 2000-2024, `DISTINCT`, notes dropped, numeric columns cast to `DECIMAL`. This is where the profiling queries (row counts, null counts, distinct elements, units, flags) run before anything is modelled.
3. **Star schema.** Four dimensions, one calendar, four fact tables.

## Dimensions

| Table | Grain | Key | Columns |
| --- | --- | --- | --- |
| `Dim_Country` | one row, Egypt | `Country_Code` (PK) | `Country_Name`, `Region`, `IncomeGroup` from the World Bank metadata |
| `Dim_Year` | one row per year, 2000-2024 | `YearNumber` (PK) | taken from `Calendar` |
| `Dim_Item` | one row per FAOSTAT item, 140 rows | `Item_ID` (PK) | `Item`, `Item_Type` = `Crop` when the item appears with element 5312, otherwise `Livestock / Processed product` |
| `Dim_Location` | one row per grid point | `Location_ID` (PK) | `LAT`, `LON`, unioned across the rainfall and temperature grids so both facts share one key |
| `Calendar` | one row per year-month | `YearMonthKey` (PK), `YearNumber` (FK) | `YearNumber`, `MonthNumber`, `MonthName`, `QuarterNumber`; `YearMonthKey = year * 100 + month` |

`Dim_Year` is separated from `Calendar` so annual facts (crops, irrigation, country-year) can key on the year alone while monthly facts key on the month.

## Facts

| Table | Grain | Key | Measures |
| --- | --- | --- | --- |
| `Fact_Crops` | item × year | `(Item_ID, YearNumber)` (PK) | `Area_Harvested_ha` (5312), `Yield_kg_per_ha` (5412), `Production_t` (5510) |
| `Fact_Irrigated` | irrigation type × year | `(Irrigation_Type, YearNumber)` (PK) | `Area_1000ha`, `Share_In_Cropland_pct` |
| `Fact_Country_Year` | country × year | `(Country_Code, YearNumber)` (PK) | `Population`, `Arable_Land_pct`, `Fertilizer_kg_per_ha`, `CO2_Agriculture_Mt` |
| `Fact_Climate` | month × grid point | `(YearMonthKey, Location_ID)` (PK) | `Rainfall_mm`, `Temperature_C` |

Every fact carries foreign keys back to `Dim_Country` and the relevant date dimension, and `Fact_Climate` also to `Dim_Location`.

## Decisions worth knowing

- **Three crop measures, not five.** The FAOSTAT QCL download carries fourteen element codes, because the domain mixes crop measures with livestock counts, laying flocks and carcass weights. Elements 5111 and 5114 turned out to count stocks rather than irrigated and rainfed area, so cleaning keeps 5312, 5412 and 5510 only. The pivot into `Fact_Crops` is `MAX(CASE WHEN Element_Code = ... END)` per item and year.
- **Left joins in `Fact_Country_Year`.** The four World Bank series have different end years, so population (1960-2024) is the driving table and the other three join onto it. A missing arable, fertilizer or emissions year leaves a null measure rather than dropping the year.
- **`YearMonthKey` is built arithmetically.** The climate files carry the month as a three-letter string, so the key comes from the year times 100 plus the month's position in a fixed string, not from a date parse.
- **Two reshape steps happen before the load.** The World Bank CSVs and the NASA POWER CSVs are wide downloads, one column per year or per month. The SQL tables hold them long. `scripts/reshape_raw.py` does that unpivot and writes one CSV per landing table into `data/load/`; `sql/01_create_database.sql` creates the tables and `sql/02_load_landing.sql` bulk loads them. The build script starts from the long tables, so the reshape is a step before it, not something it does.
- **One `clean_` table per source, no joins during cleaning.** Cleaning only filters, deduplicates and types each file. All relationships are created afterwards in the star schema, which keeps the profiling numbers and the modelled numbers traceable to the same rows.

## Validation

The script ends with an audit rather than a `SELECT *`: a row count and year range for every table in the model, plus an element and unit census on `clean_FAOSTAT_data`. The numbers to expect from a clean run are 7,185 rows in `clean_FAOSTAT_data` and 140 rows in `Dim_Item`.

The Power BI file that reads this model is not in the repo. The DAX measures it runs are exported in `dax/`, one file per page.
