/* =============================================================
   AgriTech — Full Build Script (Fixed but same structure)
   ============================================================= */

USE [AgriTech]
GO

DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'ALTER TABLE ['+SCHEMA_NAME(fk.schema_id)+'].['+OBJECT_NAME(fk.parent_object_id)+'] DROP CONSTRAINT ['+fk.name+'];' + CHAR(13)
FROM sys.foreign_keys fk
WHERE fk.referenced_object_id IN (OBJECT_ID('Dim_Year'), OBJECT_ID('Dim_Item'), OBJECT_ID('Dim_Location'), OBJECT_ID('Dim_Country'), OBJECT_ID('Calendar'));
IF LEN(@sql) > 0 EXEC sp_executesql @sql;
GO

DROP TABLE IF EXISTS Fact_Climate
DROP TABLE IF EXISTS Fact_Country_Year
DROP TABLE IF EXISTS Fact_Irrigated
DROP TABLE IF EXISTS Fact_Crops
DROP TABLE IF EXISTS Calendar
DROP TABLE IF EXISTS Dim_Year
DROP TABLE IF EXISTS Dim_Item
DROP TABLE IF EXISTS Dim_Location
DROP TABLE IF EXISTS Dim_Country
DROP TABLE IF EXISTS Dim_Soil_Properties
GO

--#Data Profiling&Cleaning
--# Based Table
GO

--01 [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT COUNT(*) FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT * FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT DISTINCT Domain FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT DISTINCT Area FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT DISTINCT Element FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT DISTINCT Item FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT DISTINCT Unit FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT DISTINCT Flag, Flag_Description FROM [dbo].[FAOSTAT_data_en_2-23-2026]
SELECT DISTINCT Element_Code, Element, Unit FROM [dbo].[FAOSTAT_data_en_2-23-2026] ORDER BY Element_Code

DROP TABLE IF EXISTS clean_FAOSTAT_data
GO
SELECT DISTINCT Domain_Code, Domain, Area_Code_M49, Area, Element_Code,
    CASE Element_Code WHEN 5312 THEN 'Area Harvested' WHEN 5412 THEN 'Yield' WHEN 5510 THEN 'Production' END AS Element,
    Item_Code_CPC, Item, Year_Code, Year, Unit, TRY_CAST([Value] AS DECIMAL(14,4)) AS [Value], Flag, Flag_Description
INTO clean_FAOSTAT_data
FROM [dbo].[FAOSTAT_data_en_2-23-2026]
WHERE Year BETWEEN 2000 AND 2024 AND Element_Code IN (5312, 5412, 5510)
GO
SELECT * FROM [dbo].[clean_FAOSTAT_data]
GO

--02 [dbo].[Irrigated Land_data_en_2-24-2026]
SELECT COUNT(*) FROM [dbo].[Irrigated Land_data_en_2-24-2026]
SELECT * FROM [dbo].[Irrigated Land_data_en_2-24-2026]
SELECT DISTINCT Element FROM [dbo].[Irrigated Land_data_en_2-24-2026]
SELECT DISTINCT Item FROM [dbo].[Irrigated Land_data_en_2-24-2026]
SELECT DISTINCT Unit FROM [dbo].[Irrigated Land_data_en_2-24-2026]

DROP TABLE IF EXISTS clean_Irrigated_Land
SELECT DISTINCT * INTO clean_Irrigated_Land FROM [dbo].[Irrigated Land_data_en_2-24-2026] WHERE Year BETWEEN 2000 AND 2024
GO
IF COL_LENGTH('clean_Irrigated_Land', 'Note') IS NOT NULL ALTER TABLE clean_Irrigated_Land DROP COLUMN Note
GO
ALTER TABLE clean_Irrigated_Land ALTER COLUMN [Value] DECIMAL(14,4)
GO
SELECT * FROM clean_Irrigated_Land
GO

--03 [dbo].[Rainfall_Monthly_2000_2024]
DROP TABLE IF EXISTS clean_Rainfall_Monthly
SELECT DISTINCT * INTO clean_Rainfall_Monthly FROM [dbo].[Rainfall_Monthly_2000_2024]
GO
ALTER TABLE clean_Rainfall_Monthly ALTER COLUMN Rainfall DECIMAL(10,2)
GO
SELECT * FROM [dbo].[clean_Rainfall_Monthly]
GO

--04 [dbo].[Temperature at 2 Meters_2000_2024]
DROP TABLE IF EXISTS clean_Temperature_at2Meters
SELECT DISTINCT * INTO clean_Temperature_at2Meters FROM [dbo].[Temperature at 2 Meters_2000_2024]
GO
ALTER TABLE clean_Temperature_at2Meters ALTER COLUMN Temperature DECIMAL(10,2)
GO
SELECT * FROM [dbo].[clean_Temperature_at2Meters]
GO

--05 Calendar table
DROP TABLE IF EXISTS Calendar
CREATE TABLE Calendar (YearNumber INT, MonthNumber INT, MonthName NVARCHAR(20), QuarterNumber INT, YearMonthKey INT NOT NULL PRIMARY KEY)
GO
DECLARE @y INT = 2000
DECLARE @m INT = 1
WHILE @y <= 2024
BEGIN
    INSERT INTO Calendar VALUES (@y, @m, DATENAME(MONTH, DATEFROMPARTS(@y, @m, 1)), (@m - 1) / 3 + 1, @y * 100 + @m)
    SET @m = @m + 1
    IF @m > 12 BEGIN SET @m = 1 SET @y = @y + 1 END
END
GO
SELECT * FROM Calendar
GO

--06 Arable Land
DROP TABLE IF EXISTS clean_Arable_Land
SELECT DISTINCT * INTO clean_Arable_Land FROM [dbo].[Arable Land] WHERE Year BETWEEN 2000 AND 2024
GO
ALTER TABLE clean_Arable_Land ALTER COLUMN Arable_land_percent DECIMAL(10,2)
GO
SELECT * FROM clean_Arable_Land
GO

--07 [dbo].[CO₂ Emissions]
DROP TABLE IF EXISTS clean_CO2Emissions
SELECT DISTINCT * INTO clean_CO2Emissions FROM [dbo].[CO₂ Emissions] WHERE Year BETWEEN 2000 AND 2024
GO
ALTER TABLE clean_CO2Emissions ALTER COLUMN CO_Emissions DECIMAL(10,2)
GO
SELECT * FROM clean_CO2Emissions
GO

--08 [dbo].[Fertilizer Use]
DROP TABLE IF EXISTS clean_Fertilizer_Use
SELECT DISTINCT * INTO clean_Fertilizer_Use FROM [dbo].[Fertilizer Use] WHERE Year BETWEEN 2000 AND 2024
GO
ALTER TABLE clean_Fertilizer_Use ALTER COLUMN Fertilizer_consumption DECIMAL(10,2)
GO
SELECT * FROM clean_Fertilizer_Use
GO

--09 [dbo].[Population]
DROP TABLE IF EXISTS clean_Population
SELECT DISTINCT * INTO clean_Population FROM [dbo].[Population] WHERE Year BETWEEN 2000 AND 2024
GO
SELECT * FROM clean_Population
GO

--10 Dim_Country
DROP TABLE IF EXISTS Dim_Country
GO
SELECT CAST(m.Country_Code AS NVARCHAR(10)) AS Country_Code, n.Country_Name, COALESCE(m.Region, 'Aggregate') AS Region,
    CASE WHEN m.Region IS NULL THEN 'Aggregate' ELSE COALESCE(m.IncomeGroup, 'Not classified') END AS IncomeGroup,
    CASE WHEN m.Region IS NULL THEN 1 ELSE 0 END AS Is_Aggregate
INTO Dim_Country
FROM [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826] m
JOIN (SELECT DISTINCT Country_Code, Country_Name FROM clean_Population) n ON n.Country_Code = m.Country_Code
GO
ALTER TABLE Dim_Country ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL
GO
ALTER TABLE Dim_Country ADD CONSTRAINT PK_Dim_Country PRIMARY KEY (Country_Code)
GO
SELECT * FROM Dim_Country
GO

--11 Dim_Year
DROP TABLE IF EXISTS Dim_Year
SELECT DISTINCT YearNumber INTO Dim_Year FROM Calendar
GO
ALTER TABLE Dim_Year ALTER COLUMN YearNumber INT NOT NULL
GO
ALTER TABLE Dim_Year ADD CONSTRAINT PK_Dim_Year PRIMARY KEY (YearNumber)
GO
ALTER TABLE Calendar ADD CONSTRAINT FK_Calendar_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber)
GO
SELECT * FROM Dim_Year
GO

--12 Dim_Item
DROP TABLE IF EXISTS Dim_Item
SELECT CAST(ROW_NUMBER() OVER (ORDER BY i.Item) AS INT) AS Item_ID, i.Item,
    CASE WHEN a.Item IS NOT NULL THEN 'Crop' ELSE 'Livestock / Processed product' END AS Item_Type
INTO Dim_Item
FROM (SELECT DISTINCT Item FROM clean_FAOSTAT_data) i
LEFT JOIN (SELECT DISTINCT Item FROM clean_FAOSTAT_data WHERE Element_Code = 5312) a ON a.Item = i.Item
GO
ALTER TABLE Dim_Item ALTER COLUMN Item_ID INT NOT NULL
GO
ALTER TABLE Dim_Item ADD CONSTRAINT PK_Dim_Item PRIMARY KEY (Item_ID)
GO
SELECT * FROM Dim_Item
GO

--13 Dim_Location
DROP TABLE IF EXISTS Dim_Location
SELECT CAST(ROW_NUMBER() OVER (ORDER BY LAT, LON) AS INT) AS Location_ID, LAT, LON
INTO Dim_Location
FROM (SELECT LAT, LON FROM clean_Temperature_at2Meters UNION SELECT LAT, LON FROM clean_Rainfall_Monthly) l
GO
ALTER TABLE Dim_Location ALTER COLUMN Location_ID INT NOT NULL
GO
ALTER TABLE Dim_Location ADD CONSTRAINT PK_Dim_Location PRIMARY KEY (Location_ID)
GO
SELECT * FROM Dim_Location
GO

--14 Fact_Crops
DROP TABLE IF EXISTS Fact_Crops
SELECT CAST('EGY' AS NVARCHAR(10)) AS Country_Code, i.Item_ID, CAST(c.Year AS INT) AS YearNumber,
    MAX(CASE WHEN c.Element_Code = 5312 THEN c.[Value] END) AS Area_Harvested_ha,
    MAX(CASE WHEN c.Element_Code = 5412 THEN c.[Value] END) AS Yield_kg_per_ha,
    MAX(CASE WHEN c.Element_Code = 5510 THEN c.[Value] END) AS Production_t
INTO Fact_Crops
FROM clean_FAOSTAT_data c JOIN Dim_Item i ON i.Item = c.Item GROUP BY i.Item_ID, c.Year
GO
ALTER TABLE Fact_Crops ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL
GO
ALTER TABLE Fact_Crops ALTER COLUMN Item_ID INT NOT NULL
GO
ALTER TABLE Fact_Crops ALTER COLUMN YearNumber INT NOT NULL
GO
ALTER TABLE Fact_Crops ADD CONSTRAINT PK_Fact_Crops PRIMARY KEY (Item_ID, YearNumber)
GO
ALTER TABLE Fact_Crops ADD CONSTRAINT FK_Fact_Crops_Country FOREIGN KEY (Country_Code) REFERENCES Dim_Country (Country_Code)
GO
ALTER TABLE Fact_Crops ADD CONSTRAINT FK_Fact_Crops_Item FOREIGN KEY (Item_ID) REFERENCES Dim_Item (Item_ID)
GO
ALTER TABLE Fact_Crops ADD CONSTRAINT FK_Fact_Crops_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber)
GO
SELECT * FROM Fact_Crops
GO

--15 Fact_Irrigated
DROP TABLE IF EXISTS Fact_Irrigated
SELECT CAST('EGY' AS NVARCHAR(10)) AS Country_Code, CAST(Year AS INT) AS YearNumber, CAST(Item AS NVARCHAR(100)) AS Irrigation_Type,
    MAX(CASE WHEN Element = 'Area' THEN [Value] END) AS Area_1000ha,
    MAX(CASE WHEN Element = 'Share in Cropland' THEN [Value] END) AS Share_In_Cropland_pct
INTO Fact_Irrigated FROM clean_Irrigated_Land GROUP BY Year, Item
GO
ALTER TABLE Fact_Irrigated ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL
GO
ALTER TABLE Fact_Irrigated ALTER COLUMN YearNumber INT NOT NULL
GO
ALTER TABLE Fact_Irrigated ALTER COLUMN Irrigation_Type NVARCHAR(100) NOT NULL
GO
ALTER TABLE Fact_Irrigated ADD CONSTRAINT PK_Fact_Irrigated PRIMARY KEY (Irrigation_Type, YearNumber)
GO
ALTER TABLE Fact_Irrigated ADD CONSTRAINT FK_Fact_Irrigated_Country FOREIGN KEY (Country_Code) REFERENCES Dim_Country (Country_Code)
GO
ALTER TABLE Fact_Irrigated ADD CONSTRAINT FK_Fact_Irrigated_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber)
GO
SELECT * FROM Fact_Irrigated
GO

--16 Fact_Country_Year
DROP TABLE IF EXISTS Fact_Country_Year
SELECT CAST(p.Country_Code AS NVARCHAR(10)) AS Country_Code, CAST(p.Year AS INT) AS YearNumber,
    p.Population, a.Arable_land_percent AS Arable_Land_pct,
    f.Fertilizer_consumption AS Fertilizer_kg_per_ha, c.CO_Emissions AS CO2_Agriculture_Mt
INTO Fact_Country_Year
FROM clean_Population p
LEFT JOIN clean_Arable_Land a ON a.Country_Code = p.Country_Code AND a.Year = p.Year
LEFT JOIN clean_Fertilizer_Use f ON f.Country_Code = p.Country_Code AND f.Year = p.Year
LEFT JOIN clean_CO2Emissions c ON c.Country_Code = p.Country_Code AND c.Year = p.Year
GO
ALTER TABLE Fact_Country_Year ALTER COLUMN Country_Code NVARCHAR(10) NOT NULL
GO
ALTER TABLE Fact_Country_Year ALTER COLUMN YearNumber INT NOT NULL
GO
ALTER TABLE Fact_Country_Year ADD CONSTRAINT PK_Fact_Country_Year PRIMARY KEY (Country_Code, YearNumber)
GO
ALTER TABLE Fact_Country_Year ADD CONSTRAINT FK_Fact_Country_Year_Country FOREIGN KEY (Country_Code) REFERENCES Dim_Country (Country_Code)
GO
ALTER TABLE Fact_Country_Year ADD CONSTRAINT FK_Fact_Country_Year_Year FOREIGN KEY (YearNumber) REFERENCES Dim_Year (YearNumber)
GO
SELECT * FROM Fact_Country_Year
GO

--17 Fact_Climate - FIXED month parsing
DROP TABLE IF EXISTS Fact_Climate
SELECT
    CAST(r.[YEAR] AS INT)*100 + CASE UPPER(LEFT(LTRIM(r.[MONTH]),3)) WHEN 'JAN' THEN 1 WHEN 'FEB' THEN 2 WHEN 'MAR' THEN 3 WHEN 'APR' THEN 4 WHEN 'MAY' THEN 5 WHEN 'JUN' THEN 6 WHEN 'JUL' THEN 7 WHEN 'AUG' THEN 8 WHEN 'SEP' THEN 9 WHEN 'OCT' THEN 10 WHEN 'NOV' THEN 11 WHEN 'DEC' THEN 12 ELSE 1 END AS YearMonthKey,
    l.Location_ID, r.Rainfall AS Rainfall_mm, t.Temperature AS Temperature_C
INTO Fact_Climate
FROM clean_Rainfall_Monthly r
JOIN clean_Temperature_at2Meters t ON t.[YEAR] = r.[YEAR] AND t.[MONTH] = r.[MONTH] AND t.LAT = r.LAT AND t.LON = r.LON
JOIN Dim_Location l ON l.LAT = r.LAT AND l.LON = r.LON
GO
ALTER TABLE Fact_Climate ALTER COLUMN YearMonthKey INT NOT NULL
GO
ALTER TABLE Fact_Climate ALTER COLUMN Location_ID INT NOT NULL
GO
ALTER TABLE Fact_Climate ADD CONSTRAINT PK_Fact_Climate PRIMARY KEY (YearMonthKey, Location_ID)
GO
ALTER TABLE Fact_Climate ADD CONSTRAINT FK_Fact_Climate_Calendar FOREIGN KEY (YearMonthKey) REFERENCES Calendar (YearMonthKey)
GO
ALTER TABLE Fact_Climate ADD CONSTRAINT FK_Fact_Climate_Location FOREIGN KEY (Location_ID) REFERENCES Dim_Location (Location_ID)
GO
SELECT * FROM Fact_Climate
GO

--#Validation - FIXED (removed Dim_Soil_Properties)
SELECT Element_Code, Element, Unit, COUNT(*) AS Rows_Count FROM clean_FAOSTAT_data GROUP BY Element_Code, Element, Unit ORDER BY Element_Code
GO
SELECT 'clean_FAOSTAT_data' AS Table_Name, COUNT(*) AS Rows_Count, MIN(Year) AS Min_Year, MAX(Year) AS Max_Year FROM clean_FAOSTAT_data
UNION ALL SELECT 'clean_Irrigated_Land', COUNT(*), MIN(Year), MAX(Year) FROM clean_Irrigated_Land
UNION ALL SELECT 'Fact_Crops', COUNT(*), MIN(YearNumber), MAX(YearNumber) FROM Fact_Crops
UNION ALL SELECT 'Fact_Irrigated', COUNT(*), MIN(YearNumber), MAX(YearNumber) FROM Fact_Irrigated
UNION ALL SELECT 'Fact_Country_Year', COUNT(*), MIN(YearNumber), MAX(YearNumber) FROM Fact_Country_Year
UNION ALL SELECT 'Fact_Climate', COUNT(*), MIN(YearMonthKey / 100), MAX(YearMonthKey / 100) FROM Fact_Climate