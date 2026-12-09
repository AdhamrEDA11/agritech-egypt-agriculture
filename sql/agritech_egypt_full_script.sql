/* =============================================================
   AgriTech — Full Build Script (Profiling, Cleaning, Star Schema)
   Scope: Egypt, 2000-2024, matching the project brief's 6 dashboard
   pages (Overview / Production & Crops / Irrigation & Water /
   Climate & Agriculture / Sustainability & Food Security / Soil).

   FIX vs the version you pasted before:
   Element Codes 5111 and 5114 are REMOVED from clean_FAOSTAT_data
   and Fact_Crops no longer has Irrigated_Area_An / Rainfed_Area_An.
   Confirmed from 4 independent sources (your own file, FAO's own
   API docs, the DBnomics mirror of FAO's QCL data, and a 2026 peer
   reviewed paper) that 5111/5114 both mean "Stocks" (livestock/bee
   headcounts), not irrigated/rainfed area - that concept doesn't
   exist in the FAOSTAT crops file at all. clean_FAOSTAT_data now
   only keeps the 3 codes that are actually correct: 5312 (Area
   Harvested), 5412 (Yield), 5510 (Production).
   The real irrigation numbers the Irrigation & Water page needs
   were never in FAOSTAT anyway - they come from Fact_Irrigated
   (built from the separate Irrigated Land file), which is untouched
   and already correct.

   This script is idempotent - re-running it from the top drops
   everything it creates first, so it can run start to finish in
   one go with no manual cleanup in between.
   ============================================================= */

USE [AgriTech]
GO

DECLARE @sql NVARCHAR(MAX) = '';
SELECT @sql +=
       'ALTER TABLE [' + OBJECT_SCHEMA_NAME(parent_object_id) + '].['
       + OBJECT_NAME(parent_object_id) + '] DROP CONSTRAINT [' + name + '];'
       + CHAR(13)
FROM sys.foreign_keys
WHERE referenced_object_id IN (
      OBJECT_ID('Dim_Year'),
      OBJECT_ID('Dim_Item'),
      OBJECT_ID('Dim_Location'),
      OBJECT_ID('Dim_Country'),
      OBJECT_ID('Calendar')
);
EXEC sp_executesql @sql;
GO

DROP TABLE IF EXISTS Fact_Climate;
DROP TABLE IF EXISTS Fact_Country_Year;
DROP TABLE IF EXISTS Fact_Irrigated;
DROP TABLE IF EXISTS Fact_Crops;
DROP TABLE IF EXISTS Calendar;
DROP TABLE IF EXISTS Dim_Year;
DROP TABLE IF EXISTS Dim_Item;
DROP TABLE IF EXISTS Dim_Location;
DROP TABLE IF EXISTS Dim_Country;
GO

-- #Data Profiling & Cleaning
-- # Based Table
GO

-- 01 [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT COUNT(*) FROM [dbo].[FAOSTAT_data_en_2-23-2026];
SELECT * FROM [dbo].[FAOSTAT_data_en_2-23-2026];
SELECT DISTINCT Domain FROM [dbo].[FAOSTAT_data_en_2-23-2026];
SELECT DISTINCT Area FROM [dbo].[FAOSTAT_data_en_2-23-2026];
SELECT DISTINCT Element FROM [dbo].[FAOSTAT_data_en_2-23-2026];
SELECT DISTINCT Item FROM [dbo].[FAOSTAT_data_en_2-23-2026];
SELECT DISTINCT Unit FROM [dbo].[FAOSTAT_data_en_2-23-2026];
SELECT DISTINCT Flag, Flag_Description FROM [dbo].[FAOSTAT_data_en_2-23-2026];

SELECT (COUNT(*) * 100.0 / (SELECT COUNT(*) FROM [dbo].[FAOSTAT_data_en_2-23-2026]))
       AS percentNull
FROM [dbo].[FAOSTAT_data_en_2-23-2026]
WHERE [Value] IS NULL;

SELECT Flag_Description,
       (COUNT(*) * 100.0 / (SELECT COUNT(*) FROM [dbo].[FAOSTAT_data_en_2-23-2026]))
       AS percentOfTotal
FROM [dbo].[FAOSTAT_data_en_2-23-2026]
GROUP BY Flag_Description;

-- this query alone shows the true Element Code -> Element mapping:
-- 5111/5114 come back as "Stocks", never "Irrigated/Rainfed Area"
SELECT DISTINCT Element_Code, Element, Unit
FROM [dbo].[FAOSTAT_data_en_2-23-2026]
ORDER BY Element_Code;

DROP TABLE IF EXISTS clean_FAOSTAT_data;

SELECT DISTINCT
       Domain_Code,
       Domain,
       Area_Code_M49,
       Area,
       Element_Code,
       CASE Element_Code
           WHEN 5312 THEN 'Area Harvested'
           WHEN 5412 THEN 'Yield'
           WHEN 5510 THEN 'Production'
       END AS Element,
       Item_Code_CPC,
       Item,
       Year_Code,
       Year,
       Unit,
       [Value],
       Flag,
       Flag_Description
INTO clean_FAOSTAT_data
FROM [dbo].[FAOSTAT_data_en_2-23-2026]
WHERE Year BETWEEN 2000 AND 2024
  AND Element_Code IN (5312, 5412, 5510); -- only the 3 real crop metrics; 5111/5114 dropped, see header note

ALTER TABLE [dbo].[clean_FAOSTAT_data]
ALTER COLUMN [Value] DECIMAL(14,4);

SELECT * FROM [dbo].[clean_FAOSTAT_data];
GO

-- 02 [dbo].[Irrigated Land_data_en_2-24-2026]
SELECT COUNT(*) FROM [dbo].[Irrigated Land_data_en_2-24-2026];
SELECT * FROM [dbo].[Irrigated Land_data_en_2-24-2026];
SELECT DISTINCT Element FROM [dbo].[Irrigated Land_data_en_2-24-2026];
SELECT DISTINCT Item FROM [dbo].[Irrigated Land_data_en_2-24-2026];
SELECT DISTINCT Unit FROM [dbo].[Irrigated Land_data_en_2-24-2026];
SELECT DISTINCT Flag, Flag_Description FROM [dbo].[Irrigated Land_data_en_2-24-2026];

SELECT (COUNT(*) * 100.0 / (SELECT COUNT(*) FROM [dbo].[Irrigated Land_data_en_2-24-2026]))
       AS percentNull
FROM [dbo].[Irrigated Land_data_en_2-24-2026]
WHERE [Value] IS NULL;

DROP TABLE IF EXISTS clean_Irrigated_Land;
SELECT DISTINCT *
INTO clean_Irrigated_Land
FROM [dbo].[Irrigated Land_data_en_2-24-2026]
WHERE Year BETWEEN 2000 AND 2024;

IF COL_LENGTH('clean_Irrigated_Land', 'Note') IS NOT NULL
    ALTER TABLE clean_Irrigated_Land DROP COLUMN Note;

ALTER TABLE clean_Irrigated_Land
ALTER COLUMN [Value] DECIMAL(14,4);

SELECT * FROM clean_Irrigated_Land;
GO

-- 03 [dbo].[Rainfall_Monthly_2000_2024]
SELECT COUNT(*) FROM [dbo].[Rainfall_Monthly_2000_2024];
SELECT * FROM [dbo].[Rainfall_Monthly_2000_2024];
SELECT DISTINCT [MONTH] FROM [dbo].[Rainfall_Monthly_2000_2024];

DROP TABLE IF EXISTS clean_Rainfall_Monthly;
SELECT DISTINCT *
INTO clean_Rainfall_Monthly
FROM [dbo].[Rainfall_Monthly_2000_2024];

ALTER TABLE clean_Rainfall_Monthly
ALTER COLUMN Rainfall DECIMAL(10,2);

SELECT * FROM [dbo].[clean_Rainfall_Monthly];
GO

-- 04 [dbo].[Temperature at 2 Meters_2000_2024]
SELECT COUNT(*) FROM [dbo].[Temperature at 2 Meters_2000_2024];
SELECT * FROM [dbo].[Temperature at 2 Meters_2000_2024];
SELECT DISTINCT [MONTH] FROM [dbo].[Temperature at 2 Meters_2000_2024];

DROP TABLE IF EXISTS clean_Temperature_at2Meters;
SELECT DISTINCT *
INTO clean_Temperature_at2Meters
FROM [dbo].[Temperature at 2 Meters_2000_2024];

ALTER TABLE clean_Temperature_at2Meters
ALTER COLUMN Temperature DECIMAL(10,2);

SELECT * FROM [dbo].[clean_Temperature_at2Meters];
GO

-- 05 Calendar table
DROP TABLE IF EXISTS Calendar;

CREATE TABLE Calendar (
    YearNumber   INT,
    MonthNumber  INT,
    MonthName    NVARCHAR(20),
    QuarterNumber INT,
    YearMonthKey INT NOT NULL PRIMARY KEY
);
GO

DECLARE @y INT = 2000;
DECLARE @m INT = 1;

WHILE @y <= 2024
BEGIN
    INSERT INTO Calendar
    VALUES (
        @y,
        @m,
        DATENAME(MONTH, DATEFROMPARTS(@y, @m, 1)),
        (@m - 1) / 3 + 1,
        @y * 100 + @m
    );

    SET @m = @m + 1;

    IF @m > 12
    BEGIN
        SET @m = 1;
        SET @y = @y + 1;
    END
END

SELECT * FROM Calendar;
GO

-- 06 Arable Land
SELECT COUNT(*) FROM [dbo].[Arable Land];
SELECT COUNT(*) FROM [dbo].[Arable Land] WHERE Arable_land_percent IS NULL;
SELECT * FROM [dbo].[Arable Land];
SELECT DISTINCT Country_Name FROM [dbo].[Arable Land];
SELECT DISTINCT Indicator_Name FROM [dbo].[Arable Land];
SELECT DISTINCT Year FROM [dbo].[Arable Land] ORDER BY Year ASC;

DROP TABLE IF EXISTS clean_Arable_Land;
SELECT DISTINCT *
INTO clean_Arable_Land
FROM [dbo].[Arable Land]
WHERE Year BETWEEN 2000 AND 2024
  AND Country_Code = 'EGY';

ALTER TABLE clean_Arable_Land
ALTER COLUMN Arable_land_percent DECIMAL(10,2);

SELECT * FROM clean_Arable_Land;
GO

-- 07 [dbo].[CO₂ Emissions]
SELECT COUNT(*) FROM [dbo].[CO₂ Emissions];
SELECT COUNT(*) FROM [dbo].[CO₂ Emissions] WHERE CO_Emissions IS NULL;
SELECT * FROM [dbo].[CO₂ Emissions];

DROP TABLE IF EXISTS clean_CO2Emissions;
SELECT DISTINCT *
INTO clean_CO2Emissions
FROM [dbo].[CO₂ Emissions]
WHERE Year BETWEEN 2000 AND 2024
  AND Country_Code = 'EGY';

ALTER TABLE clean_CO2Emissions
ALTER COLUMN CO_Emissions DECIMAL(10,2);

SELECT * FROM clean_CO2Emissions;
GO

-- 08 [dbo].[Fertilizer Use]
SELECT COUNT(*) FROM [dbo].[Fertilizer Use];
SELECT * FROM [dbo].[Fertilizer Use];
SELECT DISTINCT Country_Name FROM [dbo].[Fertilizer Use];
SELECT DISTINCT Indicator_Name FROM [dbo].[Fertilizer Use];

DROP TABLE IF EXISTS clean_Fertilizer_Use;
SELECT DISTINCT *
INTO clean_Fertilizer_Use
FROM [dbo].[Fertilizer Use]
WHERE Year BETWEEN 2000 AND 2024
  AND Country_Code = 'EGY';

ALTER TABLE clean_Fertilizer_Use
ALTER COLUMN Fertilizer_consumption DECIMAL(10,2);

SELECT * FROM clean_Fertilizer_Use;
GO

-- 09 [dbo].[Population]
SELECT COUNT(*) FROM [dbo].[Population];
SELECT * FROM [dbo].[Population];
SELECT DISTINCT Country_Name FROM [dbo].[Population];
SELECT DISTINCT Indicator_Name FROM [dbo].[Population];

DROP TABLE IF EXISTS clean_Population;
SELECT DISTINCT *
INTO clean_Population
FROM [dbo].[Population]
WHERE Year BETWEEN 2000 AND 2024
  AND Country_Code = 'EGY';

SELECT * FROM clean_Population;
GO

-- 10 Dim_Country (Egypt only - single-row dimension)
SELECT * FROM [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]
WHERE Country_Code = 'EGY';

DROP TABLE IF EXISTS Dim_Country;

SELECT
    CAST(m.Country_Code AS NVARCHAR(10)) AS Country_Code,
    n.Country_Name,
    m.Region,
    m.IncomeGroup
INTO Dim_Country
FROM [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826] m
JOIN (SELECT DISTINCT Country_Code, Country_Name FROM clean_Population) n
    ON n.Country_Code = m.Country_Code
WHERE m.Country_Code = 'EGY';

ALTER TABLE Dim_Country
ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL;

ALTER TABLE Dim_Country
ADD CONSTRAINT PK_Dim_Country PRIMARY KEY (Country_Code);

SELECT * FROM Dim_Country;
GO

-- #Data Model (Star Schema)
GO

-- 11 Dim_Year
DROP TABLE IF EXISTS Dim_Year;

SELECT DISTINCT YearNumber
INTO Dim_Year
FROM Calendar;

ALTER TABLE Dim_Year
ALTER COLUMN YearNumber INT NOT NULL;

-- the primary key comes first: SQL Server will not accept a foreign key to a
-- column that is not yet a key on the referenced side
ALTER TABLE Dim_Year
ADD CONSTRAINT PK_Dim_Year PRIMARY KEY (YearNumber);

ALTER TABLE Calendar
ADD CONSTRAINT FK_Calendar_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber);

SELECT * FROM Dim_Year;
GO

-- 12 Dim_Item
DROP TABLE IF EXISTS Dim_Item;

SELECT
    CAST(ROW_NUMBER() OVER (ORDER BY i.Item) AS INT) AS Item_ID,
    i.Item,
    CASE WHEN a.Item IS NOT NULL THEN 'Crop' ELSE 'Livestock / Processed product' END AS Item_Type
INTO Dim_Item
FROM (SELECT DISTINCT Item FROM clean_FAOSTAT_data) i
LEFT JOIN (SELECT DISTINCT Item FROM clean_FAOSTAT_data WHERE Element_Code = 5312) a
    ON a.Item = i.Item;

ALTER TABLE Dim_Item
ALTER COLUMN Item_ID INT NOT NULL;

ALTER TABLE Dim_Item
ADD CONSTRAINT PK_Dim_Item PRIMARY KEY (Item_ID);

SELECT * FROM Dim_Item;
GO

-- 13 Dim_Location (climate grid points)
DROP TABLE IF EXISTS Dim_Location;

SELECT
    CAST(ROW_NUMBER() OVER (ORDER BY LAT, LON) AS INT) AS Location_ID,
    LAT,
    LON
INTO Dim_Location
FROM (
    SELECT LAT, LON FROM clean_Temperature_at2Meters
    UNION
    SELECT LAT, LON FROM clean_Rainfall_Monthly
) l;

ALTER TABLE Dim_Location
ALTER COLUMN Location_ID INT NOT NULL;

ALTER TABLE Dim_Location
ADD CONSTRAINT PK_Dim_Location PRIMARY KEY (Location_ID);

SELECT * FROM Dim_Location;
GO

-- 14 Fact_Crops (Item x Year, Egypt) - Area Harvested / Yield / Production only
DROP TABLE IF EXISTS Fact_Crops;

SELECT
    CAST('EGY' AS NVARCHAR(10)) AS Country_Code,
    i.Item_ID,
    CAST(c.Year AS INT) AS YearNumber,
    MAX(CASE WHEN c.Element_Code = 5312 THEN c.[Value] END) AS Area_Harvested_ha,
    MAX(CASE WHEN c.Element_Code = 5412 THEN c.[Value] END) AS Yield_kg_per_ha,
    MAX(CASE WHEN c.Element_Code = 5510 THEN c.[Value] END) AS Production_t
INTO Fact_Crops
FROM clean_FAOSTAT_data c
JOIN Dim_Item i ON i.Item = c.Item
GROUP BY i.Item_ID, c.Year;

ALTER TABLE Fact_Crops
ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL;

ALTER TABLE Fact_Crops
ALTER COLUMN Item_ID INT NOT NULL;

ALTER TABLE Fact_Crops
ALTER COLUMN YearNumber INT NOT NULL;

ALTER TABLE Fact_Crops
ADD CONSTRAINT PK_Fact_Crops PRIMARY KEY (Item_ID, YearNumber);

ALTER TABLE Fact_Crops
ADD CONSTRAINT FK_Fact_Crops_Country FOREIGN KEY (Country_Code) REFERENCES Dim_Country (Country_Code);

ALTER TABLE Fact_Crops
ADD CONSTRAINT FK_Fact_Crops_Item FOREIGN KEY (Item_ID) REFERENCES Dim_Item (Item_ID);

ALTER TABLE Fact_Crops
ADD CONSTRAINT FK_Fact_Crops_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber);

SELECT * FROM Fact_Crops;
GO

-- 15 Fact_Irrigated (Irrigation type x Year, Egypt)
--     this is the REAL source for the Irrigation & Water dashboard page
DROP TABLE IF EXISTS Fact_Irrigated;

SELECT
    CAST('EGY' AS NVARCHAR(10)) AS Country_Code,
    CAST(Year AS INT) AS YearNumber,
    CAST(Item AS NVARCHAR(100)) AS Irrigation_Type,
    MAX(CASE WHEN Element = 'Area' THEN [Value] END) AS Area_1000ha,
    MAX(CASE WHEN Element = 'Share in Cropland' THEN [Value] END) AS Share_In_Cropland_pct
INTO Fact_Irrigated
FROM clean_Irrigated_Land
GROUP BY Year, Item;

ALTER TABLE Fact_Irrigated
ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL;

ALTER TABLE Fact_Irrigated
ALTER COLUMN YearNumber INT NOT NULL;

ALTER TABLE Fact_Irrigated
ALTER COLUMN Irrigation_Type NVARCHAR(100) NOT NULL;

ALTER TABLE Fact_Irrigated
ADD CONSTRAINT PK_Fact_Irrigated PRIMARY KEY (Irrigation_Type, YearNumber);

ALTER TABLE Fact_Irrigated
ADD CONSTRAINT FK_Fact_Irrigated_Country FOREIGN KEY (Country_Code) REFERENCES Dim_Country (Country_Code);

ALTER TABLE Fact_Irrigated
ADD CONSTRAINT FK_Fact_Irrigated_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber);

SELECT * FROM Fact_Irrigated;
GO

-- 16 Fact_Country_Year (Population + Arable + Fertilizer + CO2)
DROP TABLE IF EXISTS Fact_Country_Year;

SELECT
    CAST(p.Country_Code AS NVARCHAR(10)) AS Country_Code,
    CAST(p.Year AS INT) AS YearNumber,
    p.Population,
    a.Arable_land_percent AS Arable_Land_pct,
    f.Fertilizer_consumption AS Fertilizer_kg_per_ha,
    c.CO_Emissions AS CO2_Agriculture_Mt
INTO Fact_Country_Year
FROM clean_Population p
LEFT JOIN clean_Arable_Land a ON a.Country_Code = p.Country_Code AND a.Year = p.Year
LEFT JOIN clean_Fertilizer_Use f ON f.Country_Code = p.Country_Code AND f.Year = p.Year
LEFT JOIN clean_CO2Emissions c ON c.Country_Code = p.Country_Code AND c.Year = p.Year;

ALTER TABLE Fact_Country_Year
ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL;

ALTER TABLE Fact_Country_Year
ALTER COLUMN YearNumber INT NOT NULL;

ALTER TABLE Fact_Country_Year
ADD CONSTRAINT PK_Fact_Country_Year PRIMARY KEY (Country_Code, YearNumber);

ALTER TABLE Fact_Country_Year
ADD CONSTRAINT FK_Fact_Country_Year_Country FOREIGN KEY (Country_Code) REFERENCES Dim_Country (Country_Code);

ALTER TABLE Fact_Country_Year
ADD CONSTRAINT FK_Fact_Country_Year_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber);

SELECT * FROM Fact_Country_Year;
GO

-- 17 Fact_Climate (Rainfall + Temperature, Month x Location)
DROP TABLE IF EXISTS Fact_Climate;

SELECT
    CAST(r.[YEAR] AS INT) * 100
    + (CHARINDEX(UPPER(r.[MONTH]), 'JANFEBMARAPRMAYJUNJULAUGSEPOCTNOVDEC') + 2) / 3
    AS YearMonthKey,
    l.Location_ID,
    r.Rainfall AS Rainfall_mm,
    t.Temperature AS Temperature_C
INTO Fact_Climate
FROM clean_Rainfall_Monthly r
JOIN clean_Temperature_at2Meters t
    ON t.[YEAR] = r.[YEAR]
   AND t.[MONTH] = r.[MONTH]
   AND t.LAT = r.LAT
   AND t.LON = r.LON
JOIN Dim_Location l ON l.LAT = r.LAT AND l.LON = r.LON;

ALTER TABLE Fact_Climate
ALTER COLUMN YearMonthKey INT NOT NULL;

ALTER TABLE Fact_Climate
ALTER COLUMN Location_ID INT NOT NULL;

ALTER TABLE Fact_Climate
ADD CONSTRAINT PK_Fact_Climate PRIMARY KEY (YearMonthKey, Location_ID);

ALTER TABLE Fact_Climate
ADD CONSTRAINT FK_Fact_Climate_Calendar FOREIGN KEY (YearMonthKey) REFERENCES Calendar (YearMonthKey);

ALTER TABLE Fact_Climate
ADD CONSTRAINT FK_Fact_Climate_Location FOREIGN KEY (Location_ID) REFERENCES Dim_Location (Location_ID);

SELECT * FROM Fact_Climate;
GO

-- #Validation
SELECT Element_Code, Element, Unit, COUNT(*) AS Rows_Count
FROM clean_FAOSTAT_data
GROUP BY Element_Code, Element, Unit
ORDER BY Element_Code;

SELECT 'clean_FAOSTAT_data' AS Table_Name, COUNT(*) AS Rows_Count, MIN(Year) AS Min_Year, MAX(Year) AS Max_Year
FROM clean_FAOSTAT_data
UNION ALL
SELECT 'clean_Irrigated_Land', COUNT(*), MIN(Year), MAX(Year) FROM clean_Irrigated_Land
UNION ALL
SELECT 'clean_Rainfall_Monthly', COUNT(*), MIN([YEAR]), MAX([YEAR]) FROM clean_Rainfall_Monthly
UNION ALL
SELECT 'clean_Temperature_at2Meters', COUNT(*), MIN([YEAR]), MAX([YEAR]) FROM clean_Temperature_at2Meters
UNION ALL
SELECT 'clean_Arable_Land', COUNT(*), MIN(Year), MAX(Year) FROM clean_Arable_Land
UNION ALL
SELECT 'clean_CO2Emissions', COUNT(*), MIN(Year), MAX(Year) FROM clean_CO2Emissions
UNION ALL
SELECT 'clean_Fertilizer_Use', COUNT(*), MIN(Year), MAX(Year) FROM clean_Fertilizer_Use
UNION ALL
SELECT 'clean_Population', COUNT(*), MIN(Year), MAX(Year) FROM clean_Population
UNION ALL
SELECT 'Calendar', COUNT(*), MIN(YearNumber), MAX(YearNumber) FROM Calendar
UNION ALL
SELECT 'Dim_Country', COUNT(*), NULL, NULL FROM Dim_Country
UNION ALL
SELECT 'Dim_Item', COUNT(*), NULL, NULL FROM Dim_Item
UNION ALL
SELECT 'Dim_Location', COUNT(*), NULL, NULL FROM Dim_Location
UNION ALL
SELECT 'Fact_Crops', COUNT(*), MIN(YearNumber), MAX(YearNumber) FROM Fact_Crops
UNION ALL
SELECT 'Fact_Irrigated', COUNT(*), MIN(YearNumber), MAX(YearNumber) FROM Fact_Irrigated
UNION ALL
SELECT 'Fact_Country_Year', COUNT(*), MIN(YearNumber), MAX(YearNumber) FROM Fact_Country_Year
UNION ALL
SELECT 'Fact_Climate', COUNT(*), MIN(YearMonthKey / 100), MAX(YearMonthKey / 100) FROM Fact_Climate;
