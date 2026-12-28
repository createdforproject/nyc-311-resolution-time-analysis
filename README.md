# Which NYC agencies improved their median closing time?

This project uses two full years of NYC 311 requests (2024 and 2025, about 7.1 million rows). It looks at the problems handled by NYC agencies: request volumes, closing rates, shares, and how median closing time changed.

**Main finding:** the median for DPR's New Tree Request fell from about 339 days to about 6.8 days. This mostly reflects 2024 requests being closed late (88% of the closed ones in May and June 2025), compared with 2025 requests that closed quickly. The data does not show why.

## Data

- **Source:** [NYC Open Data, 311 Service Requests](https://cityofnewyork.us)
- **Period:** requests created from 1 January 2024 to 31 December 2025
- **Rows after cleaning:** 7,111,812
- **Tools:** DuckDB (SQL), pandas, Power BI (Power Query and DAX)

## Pipeline

- **Bronze:** one CSV per year, converted to Parquet and combined with `UNION ALL BY NAME`. No changes to the data.
- **Silver (`nyc_silver`):**
  - Selected columns and renamed them to `snake_case`, and added a `closed_before_created` flag.
  - Converted the three date columns to timestamps, `unique_key` to `BIGINT`, and `latitude` and `longitude` to `DOUBLE`.
  - Trimmed the text columns and upper-cased them (zip is trimmed only).
  - Set `UNSPECIFIED` to `NULL` in `status` and `borough`, and `N/A` to `NULL` in `problem_detail`.
  - Removed requests created from 1 January 2026 onwards (one row).
- **Gold:** four small summary files used by the dashboard.

| File | What it holds |
|---|---|
| `bucket.parquet` | Requests by agency and year, split into closed within 7 days, 8 to 30 days, more than 30 days, and no duration |
| `agency_problem_summary.parquet` | For each agency and problem, in 2024 and 2025: request count, share of the agency's requests, closed count and median closing time |
| `dpr_closing_timeline.parquet` | DPR New Tree Requests by the year and month they were closed |
| `DPR_table.parquet` | DPR New Tree Requests by creation month: requests, closing rate, share of closed requests closed by year-end, and median days |

"No duration" means there is no close date, or the close date is before the created date.

Medians were calculated in SQL. Closed percentages and median changes were calculated in Power BI. Key dashboard figures were cross-checked against the SQL results and match (for example, DPR's closed-within-30-days share: 46.74% in 2024 and 57.69% in 2025).

## Dashboard

### Page 1: Time to close by agency

![Time to close by agency](Power%20BI%20images/Screenshot%202026-12-27%20202108.png)

The bars show each agency's requests by duration bucket. The treemap shows request volume, with five small agencies grouped as "Others". The table shows the share of all requests closed within 30 days and the change from 2024 to 2025 in percentage points. Read DHS and EDC with care, because their "No Duration" share changed a lot. Three very small agencies (1,483 rows) are excluded.

### Page 2: Changes in median closing time

![Changes in median closing time](Power%20BI%20images/Screenshot%202026-12-27%20202120.png)

The 10 largest median decreases and increases by agency and problem, taken from each agency's top 5 problems with at least 500 closed requests in both years. The chart shows each agency's overall median.

### Page 3: DPR New Tree Request

![DPR New Tree Request](Power%20BI%20images/Screenshot%202026-12-27%20202131.png)

By creation month: requests created, closed at any time, and closed by the end of the same year. In 2024 the year-end line stays near zero, while in 2025 the three lines mostly overlap. The bar chart shows that most 2024 requests closed later, in May and June 2025.

## Findings

### DPR New Tree Request

The median closing time fell from about 339 days in 2024 to about 6.8 days in 2025 (-97.99%). Over 99% of requests were closed in both years. Requests also fell, from 21,010 to 785.

At first it looks as if fewer requests improved the median. Monthly data shows that 2024 requests peaked in April, then mostly declined, with the sharpest fall in December 2024 (877 in November to 87). Throughout 2025, monthly volume stayed below 100. I don't know why it fell, or whether requests were directed elsewhere.

93% of closed 2024 requests were closed in 2025, and 88% in May and June 2025. This is why the 2024 median is so high. Of the closed 2025 requests, 774 of 780 closed within 2025.

I don't know why the 2024 requests waited. They may have been closed in bulk, sat in a queue, or been resolved earlier but not marked closed. These are only hypotheses, so I can't say that fewer requests caused the better median.

This one problem also drives most of DPR's overall gain. DPR's share closed within 30 days rose by 10.95 points, but by only 2.71 points without New Tree Request.

### DSNY Vendor Enforcement

This was the second-largest median fall among the problems compared: from 1 hour 30 minutes in 2024 to 18 minutes in 2025 (-80.03%). All requests closed in both years, while requests rose from 25,975 to 29,117 (+12.1%), so fewer requests does not explain it.

Closing rates are high in every borough: 100% for this problem, and above 98% for DSNY's other problems. Across the five boroughs (both years combined), median closing time is 26 to 70 minutes for vendor enforcement and about 1 to 2 days for other problems. DSNY as a whole stayed stable: 96.06% of requests closed within 30 days in 2024 and 96.43% in 2025.

The resolution text is "N/A" for over 99.9% of vendor enforcement requests, so it gives no reason. The exact 18-minute median may reflect how requests are closed in the system, but that is only a hypothesis.

## Data quality

- `borough` and `status` showed almost no nulls but held `UNSPECIFIED` (5,245 and 270 rows).
- 1,904 requests (0.027%) were closed before they were created. They are flagged, counted as "No Duration" and left out of the medians.
- 122,113 requests (1.72%) have identical created and closed times. They count as closed within 7 days and are included in the medians.
- 33,587 requests are marked `CLOSED` but have no closed date, and 99.9% of them are from DHS (about a third of its requests). Their closing time can't be measured.
- 57,134 rows have "N/A" as the resolution description, almost all from DSNY. I didn't count them as missing, so missing resolution text is higher than reported.

More detail is in the [data quality log](data_quality_log.md).

## Limitations

- The data can't show why or how an agency's median changed. It shows what changed and when, so any explanation is only a hypothesis.
- Medians cover only requests with a valid duration (closed date on or after created date). They may not represent all requests, especially for DHS and EDC.
- Only two agencies were studied in depth (DPR and DSNY). The dashboard shows others, but their changes weren't investigated.
- Two years show one year-to-year change, not a trend. 2025 requests have also had less time to close than 2024 requests.

## Repository and how to reproduce

```text
Data/ gold/           4 parquet files
Power BI images/      dashboard screenshots
SQL queries/
  bronze_query.sql
  silver_query.sql
  gold_queries.sql
data_quality_log.md
README.md
```

The raw (bronze) and cleaned (silver) files are too large for GitHub, so only the gold files are included.

1. Download the 2024 and 2025 311 data from NYC Open Data, one CSV per year.
2. Convert each CSV to Parquet with all columns as text.
3. Run the SQL files in order with DuckDB, updating the file paths if needed.
4. Load the gold Parquet files into Power BI.

The source data is updated over time, so a new download may give slightly different numbers.

## Next steps

- Look at why EDC's median rose and its closed share fell.
- Use `resolution_action_updated_date` to check whether DPR and DSNY requests were updated or closed in bulk.

## AI assistance

I wrote the SQL and fixed the bugs myself. An AI assistant helped brainstorm ideas, including the choice of dataset, reviewed my queries and results, pointed out bugs and overstated conclusions, and suggested some checks, which I ran. It also helped draft the data quality log and the README.
