use [AgriTech]
--#Data Profiling&Cleaning

---01 Arable Land
select count(*)from [dbo].[Arable Land]
select count(*)from [dbo].[Arable Land]
where Arable_land_percent is null

select *from [dbo].[Arable Land]
select distinct Country_Name from [dbo].[Arable Land]
select distinct Indicator_Name from [dbo].[Arable Land]
select distinct Year from [dbo].[Arable Land]
order by Year asc
--
select *into clean_Arable_Land
from [Arable Land]
--
update clean_Arable_Land
set Arable_land_percent=cast(Arable_land_percent as decimal(10,2))

select *from clean_Arable_Land
----------------------
----------------------
--02 [dbo].[Metadata_Country_API_AG.CON.FERT.ZS_DS2_en_csv_v2_4173]
select count(*)from [dbo].[Metadata_Country_API_AG.CON.FERT.ZS_DS2_en_csv_v2_4173]
select count(*) from [dbo].[Metadata_Country_API_AG.CON.FERT.ZS_DS2_en_csv_v2_4173]
where Region is null 

select *from [dbo].[Metadata_Country_API_AG.CON.FERT.ZS_DS2_en_csv_v2_4173]
select distinct Region from [dbo].[Metadata_Country_API_AG.CON.FERT.ZS_DS2_en_csv_v2_4173]
select distinct IncomeGroup from [dbo].[Metadata_Country_API_AG.CON.FERT.ZS_DS2_en_csv_v2_4173]
--
select *into clean_Metadata_Country_API_AG_CON_FERT
from [dbo].[Metadata_Country_API_AG.CON.FERT.ZS_DS2_en_csv_v2_4173]
where Region is not null and IncomeGroup is not null

select *from clean_Metadata_Country_API_AG_CON_FERT
select distinct Country_Code from clean_Metadata_Country_API_AG_CON_FERT

----------------
---------------
---03 [dbo].[CO₂ Emissions]
select count(*)from [dbo].[CO₂ Emissions]
select count(*)from [dbo].[CO₂ Emissions]
where CO_Emissions is null 

select *from [dbo].[CO₂ Emissions]

--
select *into clean_CO2Emissions
from [dbo].[CO₂ Emissions]

--unit formate column CO₂ Emissions
update clean_CO2Emissions
set CO_Emissions =cast(CO_Emissions as decimal(10,2))

select *from clean_CO2Emissions

-----------------------
----------------------
--04 [dbo].[Metadata_Country_API_EN.GHG.CO2.AG.MT.CE.AR5_DS2_en_csv_v2_411]
select count(*)from [dbo].[Metadata_Country_API_EN.GHG.CO2.AG.MT.CE.AR5_DS2_en_csv_v2_411]
select *from [dbo].[Metadata_Country_API_EN.GHG.CO2.AG.MT.CE.AR5_DS2_en_csv_v2_411]
select distinct Region from [dbo].[Metadata_Country_API_EN.GHG.CO2.AG.MT.CE.AR5_DS2_en_csv_v2_411]
select distinct IncomeGroup from [dbo].[Metadata_Country_API_EN.GHG.CO2.AG.MT.CE.AR5_DS2_en_csv_v2_411]

--
select *into clean_Metadata_Country_API_EN_GHG_O2_AG_MT_CE_AR5_DS2
from [dbo].[Metadata_Country_API_EN.GHG.CO2.AG.MT.CE.AR5_DS2_en_csv_v2_411]
where Region is not null and IncomeGroup is not null

select *from clean_Metadata_Country_API_EN_GHG_O2_AG_MT_CE_AR5_DS2

------------------
------------------
---05 [dbo].[Fertilizer Use]
select count(*)from [dbo].[Fertilizer Use]
select *from [dbo].[Fertilizer Use]

select distinct Country_Name from [dbo].[Fertilizer Use]
select distinct [Indicator_Name] from [dbo].[Fertilizer Use]

--
select *into clean_Fertilizer_Use
from [dbo].[Fertilizer Use]

update clean_Fertilizer_Use
set [Fertilizer_consumption]=cast( [Fertilizer_consumption] as decimal(10,2))

select *from clean_Fertilizer_Use
-------------------
------------------
--06 [dbo].[Population]
select count(*)from [dbo].[Population]
select *from [dbo].[Population]

select distinct Country_Name from [dbo].[Population]
select distinct [Indicator_Name] from [dbo].[Population]
--
select distinct *into clean_Population
from [dbo].[Population]

---------------
---------------
--07 [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]
select count(*)from [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]
select count(*)from [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]
where [Region] is null

select distinct Region from [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]
select distinct IncomeGroup from [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]

--
select *into clean_Metadata_Country_population

from [dbo].[Metadata_Country_API_SP.POP.TOTL_DS2_en_csv_v2_40826]
where Region is not null and IncomeGroup is not null

select *from clean_Metadata_Country_population

