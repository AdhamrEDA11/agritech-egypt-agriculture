/* =============================================================
   AgriTech — 01, database and landing tables
   Creates the AgriTech database and the nine tables the build
   script (sql/agritech_egypt_full_script.sql) reads from.

   The tables are named and shaped as that script expects, because
   it was written against a SQL Server database where these files
   had already been imported by hand. This file is that import
   written down: same table names, same column names, same types.

   Eight of the nine come from data/load/, written by
   scripts/reshape_raw.py from the committed downloads in
   data/raw/. The ninth, the World Bank country metadata table,
   comes from data/raw/world_bank/wb_country_metadata_egypt.csv.

   Run order: 01 (this file), 02_load_landing.sql, then
   agritech_egypt_full_script.sql.
   ============================================================= */

IF DB_ID('AgriTech') IS NULL
    CREATE DATABASE [AgriTech];
GO

USE [AgriTech];
GO

/* Landing tables are dropped and rebuilt so this file can be re-run
   on an existing database without leaving old rows behind. Nothing
   in the star schema references them, so the drop order is free. */

DROP TABLE IF EXISTS [dbo].[FAOSTAT_data_en_2-23-2026];
DROP TABLE IF EXISTS [dbo].[Irrigated Land_data_en_2-24-2026];
DROP TABLE IF EXISTS [dbo].[Rainfall_Monthly_2000_2024];
DROP TABLE IF EXISTS [dbo].[Temperature at 2 Meters_2000_2024];
DROP TABLE IF EXISTS [dbo].[Arable Land];
DROP TABLE IF EXISTS [dbo].[CO₂ Emissions];
DROP TABLE IF EXISTS [dbo].[Fertilizer Use];
DROP TABLE IF EXISTS [dbo].[Population];
DROP TABLE IF EXISTS [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826];
GO

/* FAOSTAT bulk download, crops and livestock products (QCL), Egypt only.
   As delivered: one row per area x element x item x year, 1961-2024.
   Item_Code_CPC is text because 63 rows of the download carry "2351f";
   the build script only passes the column through. */
CREATE TABLE [dbo].[FAOSTAT_data_en_2-23-2026] (
    Domain_Code      NVARCHAR(10)   NULL,
    Domain           NVARCHAR(100)  NULL,
    Area_Code_M49    INT            NULL,
    Area             NVARCHAR(100)  NULL,
    Element_Code     INT            NULL,
    Element          NVARCHAR(100)  NULL,
    Item_Code_CPC    NVARCHAR(20)   NULL,
    Item             NVARCHAR(200)  NULL,
    Year_Code        INT            NULL,
    [Year]           INT            NULL,
    Unit             NVARCHAR(50)   NULL,
    [Value]          DECIMAL(18, 4) NULL,
    Flag             NVARCHAR(10)   NULL,
    Flag_Description NVARCHAR(200)  NULL,
    Note             NVARCHAR(1000) NULL
);
GO

/* FAOSTAT land use (RL), Egypt only: land equipped for irrigation and
   land actually irrigated, by year, 2000-2023. */
CREATE TABLE [dbo].[Irrigated Land_data_en_2-24-2026] (
    Domain_Code      NVARCHAR(10)   NULL,
    Domain           NVARCHAR(100)  NULL,
    Area_Code_M49    INT            NULL,
    Area             NVARCHAR(100)  NULL,
    Element_Code     INT            NULL,
    Element          NVARCHAR(100)  NULL,
    Item_Code_CPC    NVARCHAR(20)   NULL,
    Item             NVARCHAR(200)  NULL,
    Year_Code        INT            NULL,
    [Year]           INT            NULL,
    Unit             NVARCHAR(50)   NULL,
    [Value]          DECIMAL(18, 4) NULL,
    Flag             NVARCHAR(10)   NULL,
    Flag_Description NVARCHAR(200)  NULL,
    Note             NVARCHAR(1000) NULL
);
GO

/* NASA POWER / MERRA-2, 266 grid points x 25 years x 12 months = 79,800 rows.
   Long, one row per grid point per month, month as the three-letter label
   the build script maps to a month number. */
CREATE TABLE [dbo].[Rainfall_Monthly_2000_2024] (
    PARAMETER NVARCHAR(30)   NULL,
    [YEAR]    INT            NULL,
    LAT       FLOAT          NULL,
    LON       FLOAT          NULL,
    [MONTH]   NVARCHAR(3)    NULL,
    Rainfall  DECIMAL(18, 4) NULL
);
GO

CREATE TABLE [dbo].[Temperature at 2 Meters_2000_2024] (
    PARAMETER   NVARCHAR(30)   NULL,
    [YEAR]      INT            NULL,
    LAT         FLOAT          NULL,
    LON         FLOAT          NULL,
    [MONTH]     NVARCHAR(3)    NULL,
    Temperature DECIMAL(18, 4) NULL
);
GO

/* World Bank WDI downloads, wide on years as delivered, held long:
   one row per country per year per indicator. Years with no value are
   absent rather than null, which is why each indicator covers a
   different span. */

CREATE TABLE [dbo].[Arable Land] (
    Country_Name         NVARCHAR(100) NULL,
    Country_Code         NVARCHAR(10)  NULL,
    Indicator_Name       NVARCHAR(200) NULL,
    [Year]               INT           NULL,
    Arable_land_percent  FLOAT         NULL
);
GO

CREATE TABLE [dbo].[CO₂ Emissions] (
    Country_Name   NVARCHAR(100) NULL,
    Country_Code   NVARCHAR(10)  NULL,
    Indicator_Name NVARCHAR(200) NULL,
    [Year]         INT           NULL,
    CO_Emissions   FLOAT         NULL
);
GO

CREATE TABLE [dbo].[Fertilizer Use] (
    Country_Name            NVARCHAR(100) NULL,
    Country_Code            NVARCHAR(10)  NULL,
    Indicator_Name          NVARCHAR(200) NULL,
    [Year]                  INT           NULL,
    Fertilizer_consumption  FLOAT         NULL
);
GO

CREATE TABLE [dbo].[Population] (
    Country_Name   NVARCHAR(100) NULL,
    Country_Code   NVARCHAR(10)  NULL,
    Indicator_Name NVARCHAR(200) NULL,
    [Year]         INT           NULL,
    Population     BIGINT        NULL
);
GO

/* World Bank country metadata: the build script reads Region and
   IncomeGroup here to build Dim_Country. */
CREATE TABLE [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826] (
    Country_Name NVARCHAR(100) NULL,
    Country_Code NVARCHAR(10)  NULL,
    Region       NVARCHAR(100) NULL,
    IncomeGroup  NVARCHAR(100) NULL
);
GO

SELECT name AS landing_table
FROM sys.tables
ORDER BY name;
GO
