/* =============================================================
   AgriTech — 02, load the landing tables
   Bulk loads the nine files written by scripts/reshape_raw.py into
   the tables created by 01_create_database.sql.

   The path is passed in, so nothing here is machine-specific:

       sqlcmd -S localhost -U sa -C -d AgriTech \
              -v DataLoadDir="$(pwd)/data/load" \
              -i sql/02_load_landing.sql

   DataLoadDir must be a path the SQL Server service itself can read,
   not just you: a local path on the same machine, a mounted folder if
   SQL Server runs in Docker, or a share.

   FORMAT = 'CSV' keeps the quoting right: FAOSTAT item names contain
   commas ("Anise, badian, coriander...") and are quoted in the file.
   KEEPNULLS turns an empty field into NULL, which is how the 288
   empty Value cells in the crop download and the missing World Bank
   years land as NULL rather than zero.

   No CODEPAGE option: the landing files are plain ASCII (the reshape
   script writes UTF-8, and the downloads contain no non-ASCII text),
   and SQL Server on Linux rejects CODEPAGE outright.
   ============================================================= */

USE [AgriTech];
GO

TRUNCATE TABLE [dbo].[FAOSTAT_data_en_2-23-2026];
TRUNCATE TABLE [dbo].[Irrigated Land_data_en_2-24-2026];
TRUNCATE TABLE [dbo].[Rainfall_Monthly_2000_2024];
TRUNCATE TABLE [dbo].[Temperature at 2 Meters_2000_2024];
TRUNCATE TABLE [dbo].[Arable Land];
TRUNCATE TABLE [dbo].[CO₂ Emissions];
TRUNCATE TABLE [dbo].[Fertilizer Use];
TRUNCATE TABLE [dbo].[Population];
TRUNCATE TABLE [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826];
GO

BULK INSERT [dbo].[FAOSTAT_data_en_2-23-2026]
FROM '$(DataLoadDir)/faostat_data.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[Irrigated Land_data_en_2-24-2026]
FROM '$(DataLoadDir)/irrigated_land.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[Rainfall_Monthly_2000_2024]
FROM '$(DataLoadDir)/rainfall_monthly.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[Temperature at 2 Meters_2000_2024]
FROM '$(DataLoadDir)/temperature_monthly.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[Arable Land]
FROM '$(DataLoadDir)/arable_land.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[CO₂ Emissions]
FROM '$(DataLoadDir)/co2_emissions.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[Fertilizer Use]
FROM '$(DataLoadDir)/fertilizer_use.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[Population]
FROM '$(DataLoadDir)/population.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

BULK INSERT [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]
FROM '$(DataLoadDir)/country_metadata.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, KEEPNULLS, TABLOCK);
GO

SELECT 'FAOSTAT_data_en_2-23-2026' AS table_name, COUNT(*) AS rows_loaded FROM [dbo].[FAOSTAT_data_en_2-23-2026]
UNION ALL SELECT 'Irrigated Land_data_en_2-24-2026', COUNT(*) FROM [dbo].[Irrigated Land_data_en_2-24-2026]
UNION ALL SELECT 'Rainfall_Monthly_2000_2024', COUNT(*) FROM [dbo].[Rainfall_Monthly_2000_2024]
UNION ALL SELECT 'Temperature at 2 Meters_2000_2024', COUNT(*) FROM [dbo].[Temperature at 2 Meters_2000_2024]
UNION ALL SELECT 'Arable Land', COUNT(*) FROM [dbo].[Arable Land]
UNION ALL SELECT 'CO₂ Emissions', COUNT(*) FROM [dbo].[CO₂ Emissions]
UNION ALL SELECT 'Fertilizer Use', COUNT(*) FROM [dbo].[Fertilizer Use]
UNION ALL SELECT 'Population', COUNT(*) FROM [dbo].[Population]
UNION ALL SELECT 'Metadata_Country', COUNT(*) FROM [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826];
GO
