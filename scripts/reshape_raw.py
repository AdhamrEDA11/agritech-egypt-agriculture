#!/usr/bin/env python3
"""Reshape the committed raw downloads into the landing CSVs the SQL script reads.

The SQL script (sql/agritech_egypt_full_script.sql) starts from nine landing
tables. Eight of them come from the files in data/raw/, one from a World Bank
country-metadata file. Two of the sources are wide downloads (the World Bank
files carry one column per year, the NASA POWER files one column per month) and
the landing tables hold them long, one row per year or per month, so this script
does the unpivot before the load.

Input   data/raw/*.csv, data/raw/world_bank/*.csv, data/raw/world_bank/wb_country_metadata_egypt.csv
Output  data/load/*.csv, one file per landing table, column order matching
        sql/01_create_database.sql exactly, UTF-8, CRLF, RFC 4180 quoting.

Run it with no arguments from the repository root:

    python3 scripts/reshape_raw.py

Standard library only: no packages to install.
"""

import csv
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "data", "raw")
OUT = os.path.join(ROOT, "data", "load")

# The three-letter month labels the SQL script expects in [MONTH]: it reads the
# month's position out of the string 'JANFEBMARAPRMAYJUNJULAUGSEPOCTNOVDEC'.
MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
          "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]


# ---------------------------------------------------------------- helpers

def read_csv(path):
    """Read a CSV into a list of rows, tolerating the UTF-8 BOM."""
    with open(path, encoding="utf-8-sig", newline="") as f:
        return [row for row in csv.reader(f)]


def write_csv(name, header, rows):
    """Write one landing file and return the row count written."""
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, quoting=csv.QUOTE_MINIMAL, lineterminator="\r\n")
        w.writerow(header)
        for row in rows:
            w.writerow(row)
    print("  %-34s %7d rows" % (name, len(rows)))
    return len(rows)


def as_int(text):
    """'2000' -> '2000'; blanks stay blank so the column can land as NULL."""
    text = (text or "").strip()
    return str(int(float(text))) if text else ""


def as_text(text):
    return (text or "").strip()


# ------------------------------------------------- FAOSTAT (long already)

# The FAOSTAT bulk download is already one row per area x element x item x year,
# so the reshape is a rename: the download's column labels carry spaces and
# brackets, the landing table uses the underscored names the SQL script reads.
FAOSTAT_COLUMNS = [
    "Domain_Code", "Domain", "Area_Code_M49", "Area", "Element_Code", "Element",
    "Item_Code_CPC", "Item", "Year_Code", "Year", "Unit", "Value", "Flag",
    "Flag_Description", "Note",
]

FAOSTAT_LABELS = {
    "Domain Code": "Domain_Code",
    "Domain": "Domain",
    "Area Code (M49)": "Area_Code_M49",
    "Area Code": "Area_Code_M49",
    "Area": "Area",
    "Element Code": "Element_Code",
    "Element": "Element",
    "Item Code (CPC)": "Item_Code_CPC",
    "Item Code": "Item_Code_CPC",
    "Item": "Item",
    "Year Code": "Year_Code",
    "Year": "Year",
    "Unit": "Unit",
    "Value": "Value",
    "Flag": "Flag",
    "Flag Description": "Flag_Description",
    "Note": "Note",
}

# Item_Code_CPC lands as text on purpose: 63 rows of the crop download carry
# "2351f", which is not a number. The SQL script only passes the column through,
# so it stays exactly as downloaded rather than being coerced or dropped.
FAOSTAT_NUMERIC = {"Area_Code_M49", "Element_Code", "Year_Code", "Year"}


def faostat(source, out_name):
    """FAOSTAT_data_en_2-23-2026 and Irrigated Land_data_en_2-24-2026."""
    rows = read_csv(os.path.join(RAW, source))
    header = rows[0]
    index = {FAOSTAT_LABELS[label]: i for i, label in enumerate(header)}

    out = []
    for row in rows[1:]:
        if not any(cell.strip() for cell in row):
            continue
        rec = []
        for column in FAOSTAT_COLUMNS:
            cell = row[index[column]] if column in index else ""
            rec.append(as_int(cell) if column in FAOSTAT_NUMERIC else as_text(cell))
        out.append(rec)
    return write_csv(out_name, FAOSTAT_COLUMNS, out)


# ------------------------------------------ NASA POWER (wide months -> long)

NASA_COLUMNS = ["PARAMETER", "YEAR", "LAT", "LON", "MONTH", "VALUE"]
NASA_VALUE_FLAG = "-999"  # the file header's "value for missing source data"


def nasa(source, out_name, value_column):
    """Rainfall_Monthly_2000_2024 and Temperature at 2 Meters_2000_2024.

    Each data row of the download is one grid point and year with twelve month
    columns plus ANN. The landing table holds one row per month. ANN is dropped:
    it is the annual aggregate, and the SQL script derives annual figures from
    the monthly rows (mean monthly value x 12).
    """
    rows = read_csv(os.path.join(RAW, source))
    header_at = next(i for i, row in enumerate(rows) if row and row[0] == "PARAMETER")
    header = rows[header_at]
    month_at = {month: header.index(month) for month in MONTHS}

    out = []
    for row in rows[header_at + 1:]:
        if len(row) < len(header) or not row[0].strip():
            continue
        parameter, year, lat, lon = row[0], row[1], row[2], row[3]
        for month in MONTHS:
            value = row[month_at[month]].strip()
            if not value or value == NASA_VALUE_FLAG:
                value = ""
            out.append([as_text(parameter), as_int(year), as_text(lat),
                        as_text(lon), month, value])
    return write_csv(out_name, NASA_COLUMNS, out)


# ------------------------------------- World Bank (wide years -> long)

WB_COLUMNS = ["Country_Name", "Country_Code", "Indicator_Name", "Year", "VALUE"]


def world_bank(source, out_name):
    """One WDI indicator download, wide on years, to Country/Year/VALUE rows.

    The WDI CSV opens with a data-source line, a last-updated line and a blank
    line before the header, and the header's year columns start at column five.
    Years with no value for a country are skipped, which is why each indicator
    covers a different span.
    """
    rows = read_csv(os.path.join(RAW, "world_bank", source))
    header_at = next(i for i, row in enumerate(rows)
                     if row and row[0].strip() == "Country Name")
    header = rows[header_at]
    years = header[4:]

    out = []
    for row in rows[header_at + 1:]:
        if len(row) < 4:
            continue
        country_name, country_code, indicator = row[0], row[1], row[2]
        if not country_code.strip():
            continue
        for offset, year in enumerate(years):
            cell_at = 4 + offset
            if cell_at >= len(row):
                break
            value = row[cell_at].strip()
            if not value:
                continue
            out.append([as_text(country_name), as_text(country_code),
                        as_text(indicator), as_int(year), value])
    return write_csv(out_name, WB_COLUMNS, out)


# --------------------------------------- World Bank country metadata (seed)

METADATA_COLUMNS = ["Country_Name", "Country_Code", "Region", "IncomeGroup"]


def country_metadata():
    """The metadata table the SQL script reads for Dim_Country.

    The original download (Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826)
    was not committed. data/raw/world_bank/wb_country_metadata_egypt.csv holds
    Egypt's row from it, rebuilt from the World Bank country API, and is the
    committed source here.
    """
    rows = read_csv(os.path.join(RAW, "world_bank", "wb_country_metadata_egypt.csv"))
    header = [cell.strip() for cell in rows[0]]
    index = {label: i for i, label in enumerate(header)}
    out = []
    for row in rows[1:]:
        if not row or not row[index["Country_Code"]].strip():
            continue
        out.append([as_text(row[index[column]]) for column in METADATA_COLUMNS])
    return write_csv("country_metadata.csv", METADATA_COLUMNS, out)


# ---------------------------------------------------------------- main

def main():
    if not os.path.isdir(RAW):
        sys.exit("data/raw not found: run this from the repository root")
    print("writing landing CSVs to data/load/")
    total = 0
    total += faostat("faostat_crops_livestock_egypt.csv", "faostat_data.csv")
    total += faostat("faostat_irrigated_land_egypt.csv", "irrigated_land.csv")
    total += nasa("nasa_merra2_rainfall_monthly.csv", "rainfall_monthly.csv", "Rainfall")
    total += nasa("nasa_merra2_temperature_monthly.csv", "temperature_monthly.csv", "Temperature")
    total += world_bank("wb_arable_land_pct.csv", "arable_land.csv")
    total += world_bank("wb_co2_agriculture_mtco2e.csv", "co2_emissions.csv")
    total += world_bank("wb_fertilizer_consumption.csv", "fertilizer_use.csv")
    total += world_bank("wb_population_total.csv", "population.csv")
    total += country_metadata()
    print("%d rows across 9 landing files" % total)


if __name__ == "__main__":
    main()
