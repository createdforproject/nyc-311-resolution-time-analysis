with main_table as(
select try_cast("Unique Key" as bigint) as unique_key,
try_strptime("Created Date", '%m/%d/%Y %I:%M:%S %p') as created_date,
try_strptime("Closed Date", '%m/%d/%Y %I:%M:%S %p') as closed_date,
upper(trim("Agency")) as agency,
upper(trim("Agency Name")) as agency_name,
upper(trim("Problem (formerly Complaint Type)")) as problem,
case when (upper(trim("Problem Detail (formerly Descriptor)")))='N/A' then null else (upper(trim("Problem Detail (formerly Descriptor)"))) end as problem_detail,
upper(trim("Location Type")) as location_type,
trim("Incident Zip") as incident_zip,
upper(trim("Incident Address")) as incident_address,
upper(trim("City")) as city,
case when upper(trim("Status"))='UNSPECIFIED' then null else upper(trim("Status")) end  as status,
upper(trim("Resolution Description")) as resolution_description,
try_strptime("Resolution Action Updated Date",'%m/%d/%Y %I:%M:%S %p') as resolution_action_updated_date,
case when upper(trim("Borough"))='UNSPECIFIED' then null else upper(trim("Borough")) end  as borough,
upper(trim("Park Borough")) as park_borough,
upper(trim("Open Data Channel Type")) as open_data_channel_type,
try_cast("Latitude" as double) as latitude,
try_cast("Longitude" as double) as longitude
from nyc
where created_date<'2026-01-01 00:00:00'
)
select * ,case when closed_date<created_date then 'yes' else 'no' end as closed_before_created
from main_table