# NYC 311 Data Quality Log

Working draft, status as of 28 December 2026. Every number comes from the author's own query output. Each item is marked **verified** (checked by a query or two independent checks), **derived** (calculated from verified numbers) or **hypothesis** (not yet tested).

## 1. Scope and slice

**Source.** NYC Open Data, 311 Service Requests. Two CSV files (2024 and 2025) combined with UNION ALL. The raw files are untouched and not stored in the repository. Download date: about 11 November 2026 (taken from the date of the website screenshot; confirm).

**Slice rule.** `created_date >= '2024-01-01' AND created_date < '2026-01-01'` (half-open range).

| Check | Result | Status |
|---|---|---|
| Rows downloaded | 7,111,813 | verified |
| Rows shown by the NYC Open Data site for the same filter | 7,111,813 (match) | verified |
| Columns | 44, all loaded as text | verified |
| `count(*)` vs `count(distinct unique_key)` | 7,111,813 and 7,111,813 (no duplicate keys, no NULL keys) | verified on the pre-filter table; rerun on the final table: 7,111,812 and 7,111,812 |
| Rows with `created_date >= 2026-01-01` | 1, at exactly 2026-01-01 00:00:00 | verified |
| Rows after the slice rule | 7,111,812 | verified |

**Why one 2026 row was present.** The website filter "is between" includes its end value, so a request created at exactly midnight on 1 January 2026 was downloaded. The half-open rule removes it. An earlier check used `>` instead of `>=` and reported 0, which was wrong for the same reason.

**Decision.** Keep 2024 and 2025 together. Use 2025 for findings and 2024 as a repeat check (planned).

## 2. Type conversion

All 44 columns arrived as text, so the first profile could not give real date ranges (text sorts character by character). Dates were converted with `try_strptime` using a 12-hour format (`%I`, `%p`), keys with `try_cast`, and coordinates with `try_cast` to DOUBLE (an earlier FLOAT cut precision).

- Null shares after conversion matched the text profile: `closed_date` 1.65%, `resolution_action_updated_date` 0.58%, `created_date` and `unique_key` 0.00%. So no values failed to parse. **verified**
- `created_date` runs from 2024-01-01 00:00:00 (summarize minimum). A direct count of rows before 2024-01-01 returns 0 (verified), so the slice is bounded on both sides.
- Silver table: 18 of 44 columns kept (26 not carried over), plus one flag column.

## 3. Placeholders hiding behind clean-looking nulls

### 3.1 `borough`: `UNSPECIFIED`

- Raw profile showed 0.00% nulls and 6 distinct values, one being `UNSPECIFIED`. **verified**
- 5,245 rows (0.074%) converted to NULL inside the SQL. The other five values (Queens 1,705,284; Brooklyn 2,123,405; Bronx 1,574,565; Manhattan 1,447,816; Staten Island 255,498) show no spelling or case variants. **verified**
- Where the NULLs come from: DOT 2,276; TLC 1,394; Sanitation 473; Health and Mental Hygiene 368; Consumer and Worker Protection 354; NYPD 156; Parks 115; Buildings 55; Environmental Protection 35; Homeless Services 14; Sheriff 3; HPD 2 (total 5,245). DOT and TLC together are 70%. **verified**
- Likely meaning: no street location applies (taxi, highway and bridge requests). **hypothesis**, not yet tested. Rates by channel and agency are in section 6: TLC has the highest borough NULL rate within every channel.
- Of the 5,245 NULL-borough rows, 4,818 (91.9%) have no coordinates and 427 (8.1%) have both; none has only one. Verified on the current table. An earlier check that found none with coordinates came from an older version of the view and was wrong. The 4,818 come mostly from DOT (2,154) and TLC (1,331). The 427 come from DOT 122, NYPD 120, TLC 63, DSNY 54, DEP 25, DCWP 14, DOHMH 11, DPR 9, DHS 5, Sheriff 3 and DOB 1. Their city is NULL in 253 rows, a Queens place in 112, New York, Brooklyn or Bronx in 51, and a place outside NYC in 11. Verified. Zip was not checked for these rows yet.
- **Decision.** Convert to NULL and leave all 5,245 NULL, including the 427 with coordinates and the 163 whose city names a NYC place. No reliable source for a borough exists in the table, and deleting rows would break the totals.

### 3.2 `status`: `UNSPECIFIED`

- 270 rows (0.0038%) converted to NULL, which is why the raw profile showed 0.00%. **verified** (count on the silver table). A count on the raw table is **pending**.
- 256 of them have a close date (NYPD 241, Parks 9, Sanitation 4, Consumer and Worker Protection 2). **verified**
- **Decision.** Treat these as unknown status, not as conflicts between status and close date.

### 3.3 `problem_detail`: `N/A`

- 148,741 rows (2.09% of raw rows) hold `N/A`, found with and without `upper(trim())`, so there are no case or whitespace variants. **verified** (raw table, which still includes the one 2026 row)
- Converted to NULL. Cross-check: the silver table has 196,585 NULLs; minus the 148,741 N/A rows leaves 47,844 (0.673%), matching the raw profile's 0.67% (derived). The split by problem type is **pending**. `N/A` may mean "not applicable" for some problem types (for example illegal fireworks), and converting it to NULL merges that with "not recorded".

- `problem_detail` also has 42 rows holding `UNSPECIFIED`. They were not converted, and no finding depends on this column. **verified**

### 3.4 `city`: real NULLs, not placeholders

- 317,513 NULLs (4.46%), equal to the raw profile. The text `'NULL'` does not occur (checked in uppercase). Other placeholders were not checked. **verified**
- The raw profile also showed non-NYC and free-text values in this column (for example a street description and Yonkers). **verified** from the profile
- **Decision.** Do not use `city` for geography. Use `borough`.

## 4. Date logic

| Finding | Rows | Status |
|---|---|---|
| `closed_date < created_date` | 1,904 (0.027%) | verified |
| Of those, closed before 2024-01-01 | 175 | verified; assumed to be a subset of the 1,904, to confirm |
| `closed_date = created_date` | 122,113 (1.72%) | verified |
| `closed_date` after 2026-01-01 | 104,411 (1.47%) | verified; expected for late-2025 requests |
| Latest `closed_date` | 2026-11-07 | verified; shows roughly when the data was extracted |
| `closed_date` is NULL | about 1.65% | derived from profile |

- **Decision.** Keep all rows. The flag `closed_before_created` marks the 1,904 rows. Never swap or repair dates. Duration results will exclude flagged and open rows and state the number excluded.
- **Pending.** Size of the gap for the 1,904 rows (their agency and channel are in section 6), agency breakdown of the 122,113 equal-timestamp rows, and an `open` value in the flag for rows with no close date.
- Rows with equal timestamps may be real instant closures. **hypothesis**

## 5. Status and close date disagree

- `OPEN` with a close date: 2,046 rows (DOB 2,033; HPD 12; Sanitation 1). Two separate queries agree. **verified**
- A wider query counted 40,362 rows where status and close date seem inconsistent. This mixes two problems. **verified count; the rule is from memory**
  - `CLOSED` with no close date: 33,587 rows, of which DHS has 33,543 (99.9%). **derived**
  - Not closed but has a close date: 6,775 rows, of which 256 have an unknown status and are excluded, leaving about 6,519. **derived**
- Meaning of DHS: this looks like how that agency's system reports, not random errors. **hypothesis**. Filtering on `closed_date is not null` would remove nearly all DHS closed requests from any duration result.
- **Pending.** Per-agency rates, a full status by close-date cross-tab, a look at the DOB and DOT rows, and overlap with the 1,904 rows.
- **Decision (proposed).** Keep all rows, add two separate flag values, never change a status or a date.

## 6. Channel and agency analysis

Missing detail, zip NULLs and borough NULLs follow the agency more than the channel. Date errors and missing resolution text depend on agency and channel together. The cause of the pattern in the UNKNOWN channel is unknown.

| Channel | Rows | Borough NULL | Detail NULL (incl. converted N/A) | Zip NULL | City NULL | Closed before created |
|---|---|---|---|---|---|---|
| ONLINE | 2,948,308 | 2,142 | 74,847 | 12,586 | 88,396 | 78 |
| PHONE | 2,038,337 | 1,485 | 29,403 | 16,294 | 150,985 | 28 |
| MOBILE | 1,593,889 | 305 | 92,299 | 22,370 | 57,868 | 39 |
| UNKNOWN | 531,116 | 1,313 | 36 | 12,961 | 20,258 | 1,759 |
| OTHER | 162 | 0 | 0 | 2 | 6 | 0 |

- **Method.** One group by on channel and agency (5 channels, 16 agencies, 53 groups), with one count and one rate per problem; rate = group count divided by group rows. Column sums match the known totals: 7,111,812 rows, 5,245 borough NULLs, 1,904 date errors, 64,213 zip NULLs, and 66,584 missing resolution texts (confirmed by a separate direct count). **verified**
- **Agency and name.** The 16 agency codes map one to one to 16 names. An early profile showed 15 names, which was an approximate count. **verified**
- **Group size rule.** Rankings keep groups with at least 1,000 rows: 37 of 53 groups, 7,108,965 rows (99.96%). They hold all 1,904 date errors and at least 99.75% of every other problem. The 16 excluded groups hold 2,847 rows. The top groups did not change at 500 rows (40 groups) or at 5,000 rows (34 groups). **verified**
- **Date errors.** 1,753 of the 1,904 (92.1%) are DOT requests in the UNKNOWN channel: 1,753 of 239,110 rows (0.733%). The next highest rate is 0.015% (DSNY in UNKNOWN, 6 of 41,239). DOT has 1 in ONLINE, 1 in PHONE and 0 in MOBILE. **verified**. A month and problem-type breakdown is pending; the cause is unknown.
- **UNKNOWN looks like a source of records, not a way of submitting.** It holds 7.5% of rows and 92.4% of the date errors, and DOB appears only there (205,885 rows, its full total). **derived**; the explanation is a **hypothesis**.
- **Missing detail.** DHS has the highest rates: 73.2% online (22,183 of 30,290), 71.8% mobile (40,019 of 55,773) and 71.0% phone (12,325 of 17,370). NYPD has lower rates (2.8% to 4.3%) but more rows: 120,437 of 196,585 (61%) against 74,527 for DHS (38%). Mobile's 92,299 missing details are exactly DHS plus NYPD, so the channel difference is agency mix. **verified**. That detail may not apply to DHS requests is a **hypothesis**.
- **Zip NULLs.** DHS leads: 19.2% mobile (10,736 of 55,773) and 11.5% online (3,482 of 30,290). DOT sits at 4.4% to 5.6% in UNKNOWN, ONLINE and PHONE. DOE phone is 5.8% but has only 1,199 rows. That homeless-service requests lack a fixed address is a **hypothesis**.
- **Borough NULLs.** TLC has the highest rate within every channel: 3.81% mobile (257 of 6,745), 1.86% phone (330 of 17,756), 1.73% online (776 of 44,910) and 0.67% unknown (31 of 4,603). Taxi requests may have no street address (**hypothesis**). By count DOT is the largest source (2,276 of 5,245).
- **Missing resolution text (66,584 rows).** A request that is still open may have no text yet, so each agency's missing texts were split by whether the request is closed:

| Agency | Missing text | On closed requests | Share |
|---|---|---|---|
| DSNY | 21,864 | 18,382 | 84.1% |
| DEP | 4,031 | 1,474 | 36.6% |
| DOHMH | 8,930 | 1,440 | 16.1% |
| DOB | 609 | 563 | 92.4% |
| TLC | 8,568 | 677 | 7.9% |
| EDC | 13,244 | 0 | 0% |
| DPR | 9,184 | 3 | 0.03% |

DSNY in UNKNOWN alone has 16,835 of its 16,843 missing texts on closed requests, about 41% of its 40,966 closed requests, so it is a real gap. DSNY on phone (862 of 2,219), online (678 of 2,186) and mobile (6 of 614) is much lower. EDC, DPR and TLC are mostly requests that have not closed yet. The agencies above cover 66,430 of the 66,584 rows (99.8%); the rest are small groups. Counts **verified**; the readings are **hypothesis**.

A further 57,134 rows (0.80%) hold the text "N/A" in `resolution_description`, 57,125 of them DSNY. They are not included in the 66,584 NULLs or in the agency splits, so DSNY's missing text is understated. **verified**

## 7. Agency resolution time, 2024 and 2025

Most of DPR's apparent improvement came from one problem, and its cause is unknown. DSNY closed about 96% of its requests within 30 days in both years. Both are association results from two years of data, not proof of cause.

- **Rule.** Each request goes in exactly one bucket, using its dates only: within 7 days (equal timestamps included), 8 to 30 days, over 30 days, or no usable duration (no close date, or closed before it was created). Status is not used, so the 2,046 OPEN requests that have a close date are counted by their dates. Every agency and year sums to 100%. Agencies with at least 500 requests a year are kept: 13 agencies, 7,110,329 rows. The other three (Sheriff 1,111, OTI 371, 3-1-1 1) hold 1,483 rows. **verified**
- **Fair comparison.** Closed within 30 days is the measure to compare years, because every request has had at least 30 days. The over-30-days band is not comparable: 2024 requests had about 22 months to close and 2025 requests about 10. Medians use closed requests only, so a fall in the closed share makes a median less comparable. **derived**
- **DPR, agency level.** Closed within 30 days rose from 46.74% to 57.69% (+10.95 points). Without NEW TREE REQUEST it rose from 54.90% to 57.61% (+2.71 points), so about three quarters of the headline gain came from that one problem. **derived**
- **DPR, NEW TREE REQUEST.** Requests fell from 21,010 to 785 (a drop of 20,225, which is 73% of DPR's 27,551 fewer requests). Median time to close fell from about 339 days to about 6.8 days. Closed share was 99.72% and 99.36%. The monthly count fell from 877 in November 2024 to 87 in December 2024, and stayed between 32 and 99 a month in 2025. **verified**
- **DPR, timing.** Of the 20,952 closed 2024 requests, 19,576 (93.4%) closed in 2025, and 18,488 (88.2%) closed in May and June 2025. Of the 780 closed 2025 requests, 774 closed in 2025. The monthly median for 2024 requests falls about 30 days for each later creation month (474 days for January to 172 days for December). This fits a bulk closing in spring 2025 and does not show a steady gain in speed. **verified** counts, **hypothesis** for the reading.
- **DPR, other problems.** Without NEW TREE REQUEST, 5 of 10 problems had a lower median and 5 a higher one. Overgrown tree (80.21% to 70.80% closed) and root/sewer/sidewalk (93.79% to 72.56%) closed a smaller share in 2025, so their medians are not like for like. **verified**
- **DPR, why.** Not known. Fewer requests, a change in the type of request or the process, and a bulk closing of old requests all fit the numbers. December 2024 had only 87 requests and none closed within 2024, which argues against volume alone. **hypothesis**
- **DSNY.** Closed within 30 days was 96.06% in 2024 and 96.43% in 2025. Without VENDOR ENFORCEMENT no time band moved by more than 1.2 points: within 7 days 86.17% to 87.34%, 8 to 30 days 9.52% to 8.74%, over 30 days 3.84% to 2.85%, no duration 0.47% to 1.07%. **verified**
- **DSNY, vendor enforcement.** Requests rose from 25,975 to 29,117 (+12.1%), all closed in both years, and the median fell from 1 hour 30 minutes to 18 minutes. Across boroughs its median runs from 26 minutes to 1 hour 22 minutes (both years pooled), against 20 hours to 1 day 23 hours for other problems. **verified**
- **DSNY, boroughs.** Closed share is between 98.06% and 99.83% in every named borough and year. Manhattan's median fell (22 hours 49 minutes to 18 hours 21 minutes) while every other borough's rose; Staten Island's rose by about 15 hours (1 day 8:45 to 1 day 23:45). The unknown-borough group has 473 requests and is too small to read. **verified**
- **Limits.** Two years only. Medians cover closed requests only. DHS has 33,543 closed requests with no close date, so it cannot be ranked. Causes (staffing, process or routing changes) cannot be tested with this data. Only DPR and DSNY were examined in depth, and no screen was run to decide which other agencies need it.
- **Corrections made.** The first bucket table counted the 2,046 OPEN requests with a close date twice (as no duration and by their dates). A monthly median that kept only requests closed before the year ended was misleading, because later months had almost no qualifying requests. A column called closed within was a share of closed requests, not of all requests, and was renamed.

## 8. Mistakes found along the way

- The first load went through pandas and ran out of memory. The files are now read directly by DuckDB.
- The first boundary check used `>` and missed the midnight row.
- Rebuilding the view dropped the `UNSPECIFIED` rule for `borough`, so the saved Parquet briefly still held 5,245 `UNSPECIFIED` rows. The rule now sits inside the SQL.
- A first status query mixed 256 unknown-status rows into the conflict count.
- Coordinates first loaded as FLOAT and were changed to DOUBLE.
- A check on the NULL-borough rows reported none with coordinates, but the current table has 427. The first result came from an older version of the view.
- A channel table built from five CTEs, each filtered with a where clause and joined with an inner join, left out the OTHER channel (162 rows). Column totals that did not match the known totals (for example city NULLs 317,507 against 317,513) exposed it. One group by with a sum(case ...) per problem fixed it.
- Percentage columns first mixed two scales (one multiplied by 100, four not). All now use 100.0 times the count divided by the group rows.
- Ranks calculated on rounded rates created false ties (two groups both showing 0.003%). Ranks now use the unrounded rate.

## 9. Open items

1. Gap sizes for the 1,904 closed-before-created rows, and the agency breakdown of the 122,113 equal-timestamp rows.
2. Zip split (null, invalid, valid) for the 4,818 and 427 NULL-borough rows, and a positive zip format test over the whole table (13 invalid non-NULL values found so far).
3. Month and problem-type breakdown of DOT and DSNY in the UNKNOWN channel, to look for a timeline.
4. Problem-type split of the `N/A` rows in `problem_detail`, starting with DHS.
5. Status by close-date cross-tab and per-agency rates for the status conflicts, including the DHS rows.
6. Duration rule is set (section 7). Still open: DHS CLOSED requests with no close date cannot be measured, so DHS has no usable median.
7. Collapse internal double spaces in text columns, and check `park_borough` (not converted, may still hold `UNSPECIFIED`).
8. Save the final SQL in the repository and confirm the Parquet file was written from it.
9. Repeat the channel analysis for 2024 and 2025 separately.

## About this log

The SQL, the analysis plans and the readings of the results are the author's. An AI assistant was used as a reviewer: it checked queries and totals, pointed out bugs and overstated conclusions, and helped draft this log from the author's outputs. The author checked each number against their own results.
