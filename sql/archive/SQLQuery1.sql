use [AgriTech]
--#Data Profiling&Cleaning

--# Based Table
--01 [dbo].[FAOSTAT_data_en_2-23-2026]

Select count(*)from [dbo].[FAOSTAT_data_en_2-23-2026]
Select *from [dbo].[FAOSTAT_data_en_2-23-2026]
select distinct Domain from [dbo].[FAOSTAT_data_en_2-23-2026]
select distinct Area from [dbo].[FAOSTAT_data_en_2-23-2026]
select distinct Element from [dbo].[FAOSTAT_data_en_2-23-2026]
select distinct item from [dbo].[FAOSTAT_data_en_2-23-2026]
select distinct Unit from [dbo].[FAOSTAT_data_en_2-23-2026]
select distinct Flag ,Flag_Description from [dbo].[FAOSTAT_data_en_2-23-2026]
select Count(*) from  [dbo].[FAOSTAT_data_en_2-23-2026]
where Note <> null

select (count(*)*100.0/(select count(*) from [dbo].[FAOSTAT_data_en_2-23-2026])) as percentNull 
from [dbo].[FAOSTAT_data_en_2-23-2026]
where [Value] is null

select Flag_Description, (count(*)*100.0/(select count(*) from [dbo].[FAOSTAT_data_en_2-23-2026])) as percentNull 
from [dbo].[FAOSTAT_data_en_2-23-2026]
Group by Flag_Description

select distinct Item,Element ,Unit
from [dbo].[FAOSTAT_data_en_2-23-2026]
------
select *INTO clean_FAOSTAT_data
FROM [dbo].[FAOSTAT_data_en_2-23-2026]
--drop column Note 
alter table [dbo].[clean_FAOSTAT_data]
drop column note
--unit formate column Value
update [dbo].[clean_FAOSTAT_data]
set [Value]=cast(Value as decimal(14,4))

select *from  [dbo].[clean_FAOSTAT_data]
----------------------------
----------------------------
----02 [dbo].[Irrigated Land_data_en_2-24-2026]
select count(*)from [dbo].[Irrigated Land_data_en_2-24-2026]
select *from [dbo].[Irrigated Land_data_en_2-24-2026]
select distinct Domain from [dbo].[Irrigated Land_data_en_2-24-2026]
select distinct Area from [dbo].[Irrigated Land_data_en_2-24-2026]
select distinct Element from [dbo].[Irrigated Land_data_en_2-24-2026]
select distinct item from [dbo].[Irrigated Land_data_en_2-24-2026]
select distinct Unit from [dbo].[Irrigated Land_data_en_2-24-2026]
select distinct Flag ,Flag_Description from [dbo].[Irrigated Land_data_en_2-24-2026]


select (count(*)*100.0/(select count(*) from [dbo].[Irrigated Land_data_en_2-24-2026])) as percentNull 
from [dbo].[Irrigated Land_data_en_2-24-2026]
where [Value] is null

select Flag_Description, (count(*)*100.0/(select count(*) from [dbo].[Irrigated Land_data_en_2-24-2026])) as percentNull 
from [dbo].[Irrigated Land_data_en_2-24-2026]
Group by Flag_Description

select distinct Item,Element ,Unit
from [dbo].[Irrigated Land_data_en_2-24-2026]
------
select *INTO clean_Irrigated_Land
FROM [dbo].[Irrigated Land_data_en_2-24-2026]
--drop column Note 
alter table clean_Irrigated_Land
drop column note
--unit formate column Value
update clean_Irrigated_Land
set [Value]=cast(Value as decimal(14,4))

select *from  clean_Irrigated_Land
-------------------------------------
-------------------------------------
---03 [dbo].[Rainfall_Monthly_2000_2024]

select count(*)from  [dbo].[Rainfall_Monthly_2000_2024]
select *from [dbo].[Rainfall_Monthly_2000_2024]
select distinct [MONTH] from [dbo].[Rainfall_Monthly_2000_2024]
----
select *into clean_Rainfall_Monthly from [dbo].[Rainfall_Monthly_2000_2024]
--unit formate column Rainfall
update clean_Rainfall_Monthly
set Rainfall=cast(Rainfall as decimal(10,2))

select *from [dbo].[clean_Rainfall_Monthly]
-------------------
------------------
--04 [dbo].[Temperature at 2 Meters_2000_2024]
select count(*)from [dbo].[Temperature at 2 Meters_2000_2024]
select count(*)from [dbo].[Temperature at 2 Meters_2000_2024]
where PARAMETER is null 

select *from [dbo].[Temperature at 2 Meters_2000_2024]
select distinct MONTH from [dbo].[Temperature at 2 Meters_2000_2024]
--
select *into clean_Temperature_at2Meters 
from [Temperature at 2 Meters_2000_2024]

select *from [dbo].[clean_Temperature_at2Meters]

-------------
--Calendat table

CREATE TABLE Calendar (
    YearNumber INT,
    MonthNumber INT,
    MonthName NVARCHAR(20),
    QuarterNumber INT
);

DECLARE @y INT = 1960;
DECLARE @m INT = 1;

WHILE @y <= 2024
BEGIN
    INSERT INTO Calendar VALUES (
        @y, 
        @m, 
        DATENAME(MONTH, DATEFROMPARTS(@y, @m, 1)),
        (@m-1)/3 + 1
    );

    SET @m = @m + 1;
    IF @m > 12
    BEGIN
        SET @m = 1;
        SET @y = @y + 1;
    END
END

SELECT * FROM Calendar;