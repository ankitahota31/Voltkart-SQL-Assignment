--create the Vayu Air database
create database VayuAirDW

--creating 3 schemas- bronze, silver and gold
use VayuAirDW

if SCHEMA_ID('bronze') is null
begin
	exec('create schema bronze')
end;
go

if schema_id('silver') is null
begin
	exec('create schema silver')
end;
go



select SCHEMA_NAME from INFORMATION_SCHEMA.SCHEMATA
where SCHEMA_NAME in('bronze','silver', 'gold')
order by SCHEMA_NAME

--create the tables and bulk insert
/*
    Project: Vayu Air Data Warehouse
    Script: 02_create_bronze_tables.sql
    Purpose: Create raw source tables and passenger update staging table.
*/

use VayuAirDW
go

-- 1. Airports
create table bronze.bronze_airports
(
    airport_code char(3) not null,
    airport_name varchar(200) null,
    city varchar(100) null,
    country varchar(100) null,
    region varchar(100) null
);
go

bulk insert bronze.bronze_airports
from 'C:\Users\hotaa\OneDrive\Documents\DE\week2_assests & assignments\data_modelling_assignment_assets\data\bronze_airports.csv'
with
( format='csv',
  firstrow=2
)


-- 2. Aircraft
create table bronze.bronze_aircraft
(
    aircraft_code varchar(50) not null,
    model varchar(100) null,
    manufacturer varchar(100) null,
    seat_capacity int null
);
go

bulk insert bronze.bronze_aircraft
from 'C:\Users\hotaa\OneDrive\Documents\DE\week2_assests & assignments\data_modelling_assignment_assets\data\bronze_aircraft.csv'
with
( format='csv',
  firstrow=2
)

-- 3. Passengers
create table bronze.bronze_passengers
(
    passenger_id int not null,
    passenger_name varchar(200) null,
    home_airport_code char(3) null,
    frequent_flyer_tier varchar(50) null,
    signup_date date null
);
go
bulk insert bronze.bronze_passengers
from 'C:\Users\hotaa\OneDrive\Documents\DE\week2_assests & assignments\data_modelling_assignment_assets\data\bronze_passengers.csv'
with
( format='csv',
  firstrow=2
)

-- 4. Flights
create table bronze.bronze_flights
(
    flight_id int not null,
    flight_number varchar(50) null,
    origin_airport_code char(3) null,
    dest_airport_code char(3) null,
    aircraft_code varchar(50) null,
    flight_date date null
);
go

bulk insert bronze.bronze_flights
from 'C:\Users\hotaa\OneDrive\Documents\DE\week2_assests & assignments\data_modelling_assignment_assets\data\bronze_flights.csv'
with
( format='csv',
  firstrow=2
)

-- 5. Bookings
create table bronze.bronze_bookings
(
    booking_id int not null,
    passenger_id int null,
    flight_id int null,
    booking_date date null,
    travel_date date null,
    fare_class varchar(50) null,
    fare_amount decimal(12,2) null,
    tax_amount decimal(12,2) null,
    booking_status varchar(50) null,
    miles_earned int null
);
go
bulk insert bronze.bronze_bookings
from 'C:\Users\hotaa\OneDrive\Documents\DE\week2_assests & assignments\data_modelling_assignment_assets\data\bronze_bookings.csv'
with
( format='csv',
  firstrow=2
)
-- 6. Passenger updates
create table bronze.stg_passenger_updates
(
    passenger_id int not null,
    passenger_name varchar(200) null,
    home_airport_code char(3) null,
    frequent_flyer_tier varchar(50) null
);
go




select 'bronze_aircraft' as table_name, count(*) as row_count
from bronze.bronze_aircraft

union all

select 'bronze_airports' as table_name, count(*) as row_count
from bronze.bronze_airports

union all

select 'bronze_bookings' as table_name, count(*) as row_count
from bronze.bronze_bookings

union all

select 'bronze_flights' as table_name, count(*) as row_count
from bronze.bronze_flights

union all

select 'bronze_passengers' as table_name, count(*) as row_count
from bronze.bronze_passengers


/* task 1: Fact Grain and Measure Classification

 Fact Grain

The grain of `FactTicketSales` is **one row per ticket booking**.

Each row represents an individual booking transaction from `bronze_bookings`, identified by `booking_id`. The fact table retains the individual booking-level details rather than aggregating bookings.

Dimension Keys and Measures

The candidate columns from `bronze_bookings`, joined with `bronze_flights`, are classified as follows:
1.	booking_id – Degenerate Dimension (Transaction Identifier)
2.	passenger_id – Dimension Key
3.	flight_id – Dimension Key
4.	booking_date – Date Dimension Key
5.	travel_date – Date Dimension Key
6.	fare_class – Descriptive Attribute
7.	fare_amount – Additive Measure
8.	tax_amount – Additive Measure
9.	booking_status – Descriptive Attribute
10.	miles_earned – Additive Measure
11.	flight_number – Descriptive Attribute (DimFlight)
12.	origin_airport_code – Dimension Key (DimAirport)
13.	dest_airport_code – Dimension Key (DimAirport)
14.	aircraft_code – Dimension Key (DimAircraft)
15.	flight_date – Date Dimension Key (DimDate)


The business keys will be used to look up the corresponding dimension records. 
Their warehouse-generated surrogate keys will be stored as foreign keys in `FactTicketSales`.
booking_id is retained directly in the fact as a degenerate dimension because it identifies the 
individual booking transaction without requiring a separate Booking dimension.

Additive and Non-additive Measures

The additive measures are:fare_amount,tax_amount,miles_earned
and non-additive measures include average fare and cancellation rate. These should be calculated from their underlying additive measures rather than summed across reporting periods.
*/


--task 2: Create a dw schema and write the star schema DDL:this is the gold layer

if schema_id('dw') is null
begin
    exec('create schema dw')

end




use VayuAirDW
go

/*------------------------------------------
  1. DIM PASSENGER
  Source: bronze.bronze_passengers
--------------------------------------------*/

create table dw.DimPassenger
(
    -- IDENTITY(seed, increment)
    -- Generates a new surrogate key automatically.
    -- 1 = starting value, 1 = increment.

    PassengerKey int identity(1,1) primary key,

    -- Business key received from the source system.
    

    PassengerID int not null,

    -- Descriptive attributes from the source.

    PassengerName varchar(200) null,
    HomeAirportCode char(3) null,
    FrequentFlyerTier varchar(50) null,
    SignupDate date null,

  
);
go


/*------------------------------------------
  2. DIM AIRPORT
  Source: bronze.bronze_airports
--------------------------------------------*/
create table dw.DimAirport
(   AirportKey int primary key identity(1,1),
    AirportCode char(3) not null,
    AirportName varchar(100) null,
    Country varchar(100) null,
    Region varchar(100) null,

  
);
go


/*-------------------------------------------
  3. DIM AIRCRAFT
  Source: bronze.bronze_aircraft
--------------------------------------------*/

create table dw.DimAircraft
(
    -- Warehouse-generated surrogate primary key.
    AircraftKey int identity(1,1) primary key,-- Source business key.
    AircraftCode varchar(50) unique not null,    -- Descriptive aircraft attributes.
    Model varchar(100) null,
    Manufacturer varchar(100) null,
    SeatCapacity int null
);
go


/*-------------------------------------------------
  4. DIM FLIGHT
  Source: bronze.bronze_flights
---------------------------------------------------*/


create table dw.DimFlight
(
    -- Warehouse-generated surrogate primary key.
    FlightKey int identity(1,1) primary key   -- Source business key.
    FlightID int unique not null ,-- Descriptive flight attribute.
    FlightNumber varchar(50) null,
 
);
go


-- creating and loading the fact table
use VayuAirDW
create table dw.FactSales
( booking_id int,
  booking_key int,
  passenger_key int,
  flight_key int foreign key references dw.DimFlight(flightkey),
  aircraft_key int,
  origin_airportkey int,
  dest_airportkey int,
  BookingDateKey  INT,
  FareAmount decimal(12,2)
)


--task 3- create DimDate and load dimensions and facts from bronze layer


create table dw.DimDate
(
    DateKey int not null primary key,
    FullDate date not null,
    [Day] tinyint not null,
    DayName varchar(10) not null,
    [Month] tinyint not null,
    MonthName varchar(10) not null,
    [Quarter] tinyint not null,
    [Year] smallint not null,
    IsWeekend bit not null
);
go

; with DateSeries as
( select cast('2021-01-01' as date) as calendar_date
union all

select DATEADD(day,1,calendar_date) from DateSeries
where calendar_date<'2026-03-31'
)
insert into dw.dimDate
( DateKey,
    FullDate,
    [Day],
    DayName,
    [Month],
    MonthName,
    [Quarter],
    [Year],
    IsWeekend
)
select
CONVERT(int, convert(char(8),calendar_date,112)),
calendar_date,
day(calendar_date),
DATENAME(weekday,calendar_date),
month(calendar_date),
DATENAME(month,calendar_date),
DATEPART(quarter,calendar_date),
year(calendar_date),
case 
    when datediff(day,'20201228',calendar_date) % 7 in (5,6)
    then 1
    else 0
end
from DateSeries
option (maxrecursion 0)

-- checking tables exists

select SCHEMA_NAME(schema_id) as schemnaname,
name as tablename,
'exists' as status
from sys.tables
where name in('DimFlight','DimPassenger','DimAircraft','DimAirport')



--loading all dimensions
insert into dw.DimPassenger(PassengerID,PassengerName,HomeAirportCode,FrequentFlyerTier,SignupDate)
select distinct 
passenger_id,
passenger_name,
home_airport_code,
frequent_flyer_tier,
signup_date
from bronze.bronze_passengers;
go

insert into dw.DimAircraft(AircraftCode,Model,Manufacturer,SeatCapacity)
select distinct
aircraft_code,
model,
manufacturer,
seat_capacity
from bronze.bronze_aircraft

SELECT
    COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dw'
  AND TABLE_NAME = 'DimAirport'



insert into dw.DimAirport(AirportCode,AirportName,City,Country,Region)
select distinct
airport_code,
airport_name,
city,
country,
region
from bronze.bronze_airports

insert into dw.DimFlight(FlightID,FlightNumber)
select distinct
flight_id,
flight_number
from bronze.bronze_flights

alter table dw.factSales add booking_key int identity(1,1) primary key

--fact loading
insert into dw.FactSales(booking_id,passenger_key,flight_key,aircraft_key,origin_airportkey,
dest_airportkey,BookingDateKey,FareAmount)
select b.booking_id, p.PassengerKey,fl.FlightKey,ac.AircraftKey,ap_origin.AirportKey,
ap_dest.AirportKey,d.DateKey,b.fare_amount
from bronze.bronze_bookings b
join dw.DimPassenger  p
on b.passenger_id=p.PassengerID

join bronze.bronze_flights f on b.flight_id=f.flight_id

join dw.DimFlight fl on f.flight_id=fl.FlightID
join dw.DimAircraft ac on f.aircraft_code=ac.AircraftCode
join dw.DimAirport ap_origin on f.origin_airport_code=ap_origin.AirportCode
join dw.DimAirport ap_dest on f.origin_airport_code=ap_dest.AirportCode
join dw.DimDate d on b.booking_date=d.FullDate 



/*task 4  Snowflake the geography. Normalise the airport dimension into three linked
tables: airport, city, and country. Load them, and write one sentence on the trade-off you are 
making. Acceptance criteria: three linked tables with foreign keys; a query can resolve an 
airport all the way up to its country.*/

create table dw.DimCountry
(countrykey int primary key identity(1,1),
countryname varchar(50)
)

create table dw.DimCity
(citykey int primary key identity(1,1),
cityname varchar(50),
countrykey int foreign key references dw.DimCountry(countrykey)
)

create table dw.DimAirport_new
( airportkey int primary key identity(1,1),
city_key int foreign key references dw.DimCity(citykey),
airportcode char(3),
airportname varchar(50)
)

insert into Dw.DimCountry(countryname)
select distinct Country
from dw.DimAirport

--checking if distinct country names are inserted 
select distinct country,
(select COUNT(distinct country) as total_rows from dw.DimAirport) as total_rows
from dw.DimAirport ;

select COUNT(countryname)  as total_rows
from dw.DimCountry

insert into dw.DimCity(cityname)
select CONCAT(country,'-',City)
from dw.DimAirport/*distinct city-country combinations into DimCity.
Because two different countries can have cities with the same name*/


insert into dw.DimAirport_new(airportcode,airportname,city_key)
select a.AirportCode,a.AirportName,c.citykey
from dw.DimAirport a
join
dw.DimCity c
on concat(a.country,'-',a.city)=c.cityname

/* trade off: "Normalising airport geography into separate Airport, City, and Country tables reduces data 
redundancy and improves data consistency,but introduces additional joins and query complexity when 
retrieving geographical information.*/

-- task 5- SCD type 2
-- adding 3 additional columns to dimPassenger for SCD
alter table dw.DimPassenger 
add 
    is_current bit not null default 1,
    effectivedate_from date null,
    effectivedate_to date null

update dw.DimPassenger
set 
    effectivedate_from =cast(getdate() as date),
    effectivedate_to = '9999-12-31'
where is_current =1;

bulk insert bronze.stg_passenger_updates
from 'C:\Users\hotaa\Downloads\stg_passenger_updates'
with
(   firstrow=2,
    format='csv'
)

select * from dw.dimPassenger

select sp.passenger_id,
sp.passenger_name,
sp.home_airport_code,
sp.frequent_flyer_tier,
bp.PassengerID,
bp.PassengerName,
bp.HomeAirportCode,
bp.FrequentFlyerTier
from bronze.stg_passenger_updates sp
left join dw.DimPassenger bp
on bp.PassengerID=sp.passenger_id

begin transaction
--update existing passengers

update d
set d.is_current=0,
    d.effectivedate_to=DATEADD(day,-1,cast(getdate() as date))
from dw.DimPassenger d
join bronze.stg_passenger_updates s
    on d.PassengerID=s.passenger_id
where d.is_current=1
and 
    ( d.FrequentFlyerTier <> s.frequent_flyer_tier
    or d.HomeAirportCode <> s.home_airport_code)

end ;
--insert new passengers


insert into dw.DimPassenger
--all the new records 
(PassengerID,PassengerName,HomeAirportCode,FrequentFlyerTier,is_current,effectivedate_from,effectivedate_to)
select
s.passenger_id,
s.passenger_name,
s.home_airport_code,
s.frequent_flyer_tier,
1,
cast(getdate() as date),
'9999-12-31'
from bronze.stg_passenger_updates s
join dw.DimPassenger d
on s.passenger_id=d.PassengerID
where d.is_current=0 
and d.effectivedate_to= dateadd(day,-1,cast(getdate() as date))

union all
--new versions of records that are updated
select 
s.passenger_id,
s.passenger_name,
s.home_airport_code,
s.frequent_flyer_tier,
1,
cast(getdate() as date),
'9999-12-31'
from bronze.stg_passenger_updates s
where not exists
( select 1 from dw.DimPassenger d
  where d.PassengerID=s.passenger_id
)

--updating the signup dates of existing passengers in the new records
update new_record
set 
    new_record.SignupDate=old_record.SignupDate
from dw.DimPassenger new_record
join dw.DimPassenger old_record
on new_record.PassengerID=old_record.PassengerID
where
old_record.is_current=0
and new_record.is_current=1


select convert(date,convert(char(8),min(BookingDateKey)),112) as min,
convert(date,convert( char(8),max(BookingDateKey)),112) as max
from dw.FactSales


select *,
convert(date,convert( char(8),BookingDateKey),112) [date]
from dw.FactSales
order by [date]


alter table dw.factsales
drop constraint [PK__FactSale__AC7C9E04E2652917]

--creating partitioning function
CREATE PARTITION FUNCTION pfSalesDate (int)
AS RANGE RIGHT FOR VALUES (
    20241101, 20241201,
    20250101, 20250201, 20250301, 20250401, 20250501, 20250601,
    20250701, 20250801, 20250901, 20251001, 20251101, 20251201,
    20260101, 20260201, 20260301, 20260401
);

--partition scheme
create partition scheme psSalesDate
as partition pfSalesDate
all to ([primary])


CREATE CLUSTERED INDEX CIX_FactSales_DateKey
ON dw.FactSales (bookingdateKey)
ON psSalesDate (bookingdatekey);

--query on the partition -- Revenue Jan to March 2025
select count(*) as rows_found,
sum(fareamount) as totalrevenue
from dw.FactSales
where BookingDateKey>=20250101 and BookingDateKey<20250401;

--filter on a non partition column 
SELECT COUNT(*) AS rows_found, SUM(FareAmount) AS revenue
FROM dw.FactSales 
WHERE passenger_key = 903;

/* Why Query 1 prunes: The table is partitioned by month on DateKey. 
The query filters on DateKey, so SQL Server can work out from the boundary values that only 
partitions 4, 5 and 6 (Jan, Feb, Mar 2025) can hold matching rows. 
It reads those 3 and skips the other 16.There is index seek here.

Why Query 2 doesn't: The query filters on CustomerKey, which isn't the partition column. 
Rows are placed in partitions by date, not by customer, so customer 903's rows 
could be in any month. SQL Server can't exclude any partition, so it reads all 19.This does involve
index scan*/

--task 7--creating the medallion layer, bronze and gold are created,currentlu creating silver

/* business rules- duplicate and invalid data*/
select ROW_NUMBER() over(partition by booking_id order by booking_id) as serial_number,
* from bronze.bronze_bookings 
order by serial_number desc


SELECT *
FROM bronze.bronze_bookings
WHERE booking_id IS NULL
   OR passenger_id IS NULL
   OR flight_id IS NULL
   OR booking_date IS NULL
   OR fare_amount IS NULL
   OR fare_amount < 0;


SELECT passenger_id, COUNT(*) AS RecordCount
FROM bronze.bronze_passengers
GROUP BY passenger_id
HAVING COUNT(*) > 1;



SELECT *
FROM bronze.bronze_aircraft
WHERE aircraft_code IS NULL;
--no invalid or duplicate data found

--creating and inserting silver data

create table silver.silver_bookings
(
    booking_id int not null,
    passenger_id int null,
    flight_id int null,
    booking_date date null,
    travel_date date null,
    fare_class varchar(50) null,
    fare_amount decimal(12,2) null,
    tax_amount decimal(12,2) null,
    booking_status varchar(50) null,
    miles_earned int null
);
go

create table silver.passengers
(   passenger_id int not null,
    passenger_name varchar(200) null,
    home_airport_code char(3) null,
    frequent_flyer_tier varchar(50) null,
    signup_date date null
)


insert into silver.silver_bookings
select * FROM bronze.bronze_bookings;


insert into silver.passengers
select * FROM bronze.bronze_passengers;