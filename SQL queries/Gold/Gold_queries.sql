--bucket.parquet


create or replace view bucket_table as
with '2024_table' as(
select agency,
sum(case when ((closed_date>created_date) or (closed_date=created_date)) and(closed_date-created_date<=interval '7 days') then 1 else 0 end) as less_than_7_days,
sum(case when (((closed_date-created_date>interval '7 days')) and (closed_date-created_date)<=interval '30 days') then 1 else 0 end) as more_than_7_less_than_30,
sum(case when ((closed_date>created_date) or (closed_date=created_date)) and closed_date-created_date>interval '30 days' then 1 else 0 end) as more_than_30_days,
sum(case when (closed_date is null or created_date>closed_date) then 1 else 0 end) as no_duration_2024,
round(sum(case when status='OPEN' then 1 else 0 end)*100.0/count(status),3) as pct_2024,
count(*) as total_count
from nyc_silver
where created_date<'2025-01-01 00:00:00' 
group by agency
having total_count>=500
),
'2025_table' as(
select agency,
sum(case when ((closed_date>created_date) or (closed_date=created_date)) and  (closed_date-created_date<=interval '7 days') then 1 else 0 end) as less_than_7_days,
sum(case when ((closed_date-created_date>interval '7 days') and (closed_date-created_date)<=interval '30 days') then 1 else 0 end) as more_than_7_less_than_30,
sum(case when ((closed_date>=created_date) and closed_date-created_date>interval '30 days') then 1 else 0 end) as more_than_30_days,
sum(case when (closed_date is null or created_date>closed_date) then 1 else 0 end) as no_duration_2025,
round(sum(case when status='OPEN' then 1 else 0 end)*100.0/count(status),3) as pct_2025,
count(*) as total_count
from nyc_silver
where created_date>='2025-01-01 00:00:00' and created_date<'2026-01-01 00:00:00' 
group by agency
having total_count>=500
)
select t24.agency,
t24.less_than_7_days as within_7_days_2024_count,
round(t24.less_than_7_days*100.0/t24.total_count,2) as pct_of_rows_within_7_days_2024,
t24.more_than_7_less_than_30 as within_7_and_30_days_2024_count,
round(t24.more_than_7_less_than_30*100.0/t24.total_count,2) as pct_rows_between_7_and_30_days_2024,
t24.more_than_30_days as more_than_30_days_2024_count,
round(t24.more_than_30_days*100.0/t24.total_count,2) as pct_more_than_30_days_2024,
t24.no_duration_2024,
round(t24.no_duration_2024*100.0/t24.total_count,2) as no_duration_2024_pct,
t25.less_than_7_days as within_7_days_2025_count,
round(t25.less_than_7_days*100.0/t25.total_count,2) as pct_of_rows_within_7_days_2025,
t25.more_than_7_less_than_30 as within_7_and_30_days_2025_count,
round(t25.more_than_7_less_than_30*100.0/t25.total_count,2) as pct_rows_between_7_and_30_days_2025,
t25.more_than_30_days as more_than_30_days_2025_count,
round(t25.more_than_30_days*100.0/t25.total_count,2) as pct_more_than_30_days_2025,
round((t25.less_than_7_days*100.0/t25.total_count)-(t24.less_than_7_days*100.0/t24.total_count),2) as within_7_days_pct_diff,
round((t25.more_than_7_less_than_30*100.0/t25.total_count)-(t24.more_than_7_less_than_30*100.0/t24.total_count),2) as between_7_and_30_pct_diff,
round((t25.more_than_30_days*100.0/t25.total_count)-(t24.more_than_30_days*100.0/t24.total_count),2) as more_than_30_days_pct_diff,
within_7_days_2025_count-within_7_days_2024_count as within_7_days_count_diff,
within_7_and_30_days_2025_count-within_7_and_30_days_2024_count as within_7_and_30_days_count_diff,
more_than_30_days_2025_count-more_than_30_days_2024_count as more_than_30_days_count_diff,
t25.no_duration_2025,
round(t25.no_duration_2025*100.0/t25.total_count,2) as no_duration_2025_pct,
round((t25.no_duration_2025*100.0/t25.total_count)-(t24.no_duration_2024*100.0/t24.total_count),2) as no_duration_diff,
t25.total_count-t24.total_count as count_diff,
round((sum(t24.less_than_7_days) over() + sum(t24.more_than_7_less_than_30) over() + 
sum(t24.more_than_30_days) over() + sum(t24.no_duration_2024) over())*100.0/sum(t24.total_count) over()) as pct_for_2024,
round((sum(t25.less_than_7_days) over() + sum(t25.more_than_7_less_than_30) over() +
sum(t25.more_than_30_days) over () + sum(t25.no_duration_2025) over())*100.0/sum(t25.total_count) over()) as pct_for_2025
from '2024_table' t24
inner join '2025_table' t25 on t24.agency=t25.agency;


--agency_problem_summary.parquet


with problem_2024_table as(
select agency,problem,count(*) as problem_count,
round(count(*)*100.0/(sum(count(*)) over(partition by agency)),2) as pct_2024_share,
sum(case when closed_date>=created_date then 1 else null end) as problem_2024_closed_count,
median(case when closed_date>=created_date then (closed_date-created_date) else null end) as problem_median_2024,
dense_rank() over(partition by agency order by count(*) desc) as rnk
from nyc_silver
where created_date<'2025-01-01 00:00:00'
group by agency,problem
),
problem_2025_table as(
select agency,problem,count(*) as problem_count,
round(count(*)*100.0/(sum(count(*)) over(partition by agency)),2) as pct_2025_share,
sum(case when closed_date>=created_date then 1 else null end) as problem_2025_closed_count,
median(case when closed_date>=created_date then (closed_date-created_date) else null end) as problem_median_2025,
dense_rank() over(partition by agency order by count(*) desc) as rnk
from nyc_silver
where created_date>='2025-01-01 00:00:00' and created_date<'2026-01-01 00:00:00'
group by agency,problem
),
total_2024_median as(
select agency,count(*) as total_count_2024,
median(case when closed_date>=created_date then (closed_date-created_date) else null end) as median_2024
from nyc_silver
where created_date<'2025-01-01 00:00:00'
group by agency
having count(*)>=500
),
total_2025_median as(
select agency,count(*) as total_count_2025,
median(case when closed_date>=created_date then (closed_date-created_date) else null end) as median_2025
from nyc_silver
where created_date>='2025-01-01 00:00:00' and created_date<'2026-01-01 00:00:00'
group by agency 
having count(*)>=500
)
select coalesce(t24.agency,t25.agency) as agency,
coalesce(t24.problem,t25.problem) as problem,
t24m.total_count_2024,
t25m.total_count_2025,
t24m.median_2024,
t25m.median_2025,
t24.problem_count as problem_count_2024,
t24.pct_2024_share,
t24.problem_2024_closed_count,
t24.problem_median_2024,
t25.problem_count as problem_count_2025,
t25.pct_2025_share,
t25.problem_2025_closed_count,
t25.problem_median_2025,
round((extract(epoch from t25.problem_median_2025)-extract(epoch from t24.problem_median_2024))*100.0/(nullif(extract(epoch from t24.problem_median_2024),0)),2) as median_change_pct,
round(t24.problem_2024_closed_count*100.0/t24.problem_count,2) as closed_problem_count_2024_pct,
round(t25.problem_2025_closed_count*100.0/t25.problem_count,2) as closed_problem_count_2025_pct
from problem_2024_table t24 
full outer join problem_2025_table t25 on t24.agency=t25.agency and t24.problem=t25.problem
inner join total_2024_median t24m on coalesce(t24.agency,t25.agency)=t24m.agency
inner join total_2025_median t25m on coalesce(t24.agency,t25.agency)=t25m.agency
where t24.rnk<=5 or t25.rnk<=5 
order by round((extract(epoch from t25.problem_median_2025)-extract(epoch from t24.problem_median_2024))*100.0/(nullif(extract(epoch from t24.problem_median_2024),0)),2) desc;



--DPR_table.parquet


with table_2024 as(
select agency,problem,extract(month from created_date) as month,
count(*) filter(where closed_date>=created_date) as closed_count_2024,
count(*) as total_count_2024,
round((count(*) filter(where closed_date>=created_date))*100.0/count(*),2) as closed_pct_2024,
count(*) filter(where closed_date>=created_date and closed_date<'2025-01-01 00:00:00') as closed_counts_within_2024,
round((count(*) filter(where closed_date>=created_date and closed_date<'2025-01-01 00:00:00'))*100.0/nullif(count(*) filter(where closed_date>=created_date),0),2) as pct_of_closed_that_closed_by_year_end_2024,
median(closed_date-created_date) filter(where closed_date>=created_date and closed_date<'2025-01-01 00:00:00') as median_per_month_closed_2024,
median(closed_date-created_date) filter(where closed_date>=created_date) as median_per_month_2024
from nyc_silver
where created_date<'2025-01-01 00:00:00' and agency='DPR' and problem='NEW TREE REQUEST'
group by agency,problem,extract(month from created_date)
order by month asc
),
table_2025 as(
select agency,problem,extract(month from created_date) as month,
count(*) filter(where closed_date>=created_date) as closed_count_2025,
count(*) as total_count_2025,
round((count(*) filter(where closed_date>=created_date))*100.0/count(*),2) as closed_pct_2025,
count(*) filter(where closed_date>=created_date and closed_date>='2025-01-01 00:00:00' and closed_date<'2026-01-01 00:00:00') as closed_counts_within_2025,
round((count(*) filter(where closed_date>=created_date and closed_date>='2025-01-01 00:00:00' and closed_date<'2026-01-01 00:00:00'))*100.0/nullif(count(*) filter(where closed_date>=created_date),0),2) as pct_of_closed_that_closed_by_year_end_2025,
median(closed_date-created_date) filter(where closed_date>=created_date and closed_date>='2025-01-01 00:00:00' and closed_date<'2026-01-01 00:00:00') as median_per_month_closed_2025,
median(closed_date-created_date) filter(where closed_date>=created_date) as median_per_month_2025
from nyc_silver
where created_date>='2025-01-01 00:00:00' and created_date<'2026-01-01 00:00:00' and agency='DPR' and problem='NEW TREE REQUEST'
group by agency,problem,extract(month from created_date)
)
select t24.agency,
t24.problem,
t24.month,
t24.total_count_2024,
t25.total_count_2025,
t24.closed_count_2024,
t25.closed_count_2025,
t24.closed_pct_2024,
t25.closed_pct_2025,
t24.closed_counts_within_2024,
t25.closed_counts_within_2025,
t24.pct_of_closed_that_closed_by_year_end_2024,
t25.pct_of_closed_that_closed_by_year_end_2025,
t24.median_per_month_2024,
t25.median_per_month_2025
from table_2024 t24 
inner join table_2025 t25 on t24.agency=t25.agency and t24.problem=t25.problem and t24.month=t25.month;




--dpr_closing_timeline


select agency,problem,
extract(year from closed_date) as year,
extract(month from closed_date) as month,
count(*) filter(where created_date<'2025-01-01 00:00:00') as tickets_created_in_2024_count_and_closed,
count(*) filter(where created_date<'2025-01-01 00:00:00' and (closed_date>='2025-01-01 00:00:00' and closed_date<'2026-01-01 00:00:00')) as tickets_created_2024_closed_2025_count,
count(*) filter(where created_date>='2025-01-01 00:00:00' and created_date<'2026-01-01 00:00:00') as tickets_created_in_2025_count_and_closed,
count(*) filter(where created_date>='2025-01-01 00:00:00' and (closed_date>='2025-01-01 00:00:00' and closed_date<'2026-01-01 00:00:00')) as tickets_created_2025_closed_2025_count,
round(count(*) filter(where created_date<'2025-01-01 00:00:00' and (closed_date>='2025-01-01 00:00:00' and closed_date<'2026-01-01 00:00:00'))*100.0/nullif(count(*) filter(where created_date<'2025-01-01 00:00:00'),0),2) as created_2024_closed_2025_pct,
round(count(*) filter(where created_date>='2025-01-01 00:00:00' and (closed_date>='2025-01-01 00:00:00' and closed_date<'2026-01-01 00:00:00'))*100.0/nullif(count(*) filter(where created_date>='2025-01-01 00:00:00' and created_date<'2026-01-01 00:00:00'),0),2) as created_2025_closed_2025
from nyc_silver
where agency='DPR' and problem='NEW TREE REQUEST' and closed_date>=created_date
group by agency,problem,extract(year from closed_date),extract(month from closed_date)
order by year asc, month asc;

