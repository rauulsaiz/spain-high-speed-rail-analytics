# Power BI

## Connecting to PostgreSQL

1. In Power BI Desktop, go to **Get data → PostgreSQL database**.
2. Server: `localhost:5432` · Database: `rail`.
3. Data connectivity mode: **Import**.
4. Use database credentials (the user and password from `.env`).
5. Select **only tables in the `mart` schema**: `dim_*` and `fact_*`.
6. In Model view, check the relationships: each dimension → fact relationship is one-to-many with a single filter direction.
7. Mark `mart.dim_date` as the date table.

> On a clean machine you may need the Npgsql provider. Recent Power BI versions include it.

## DAX measures (planned)

| Measure | Definition (draft) | Used for |
|---------|--------------------|----------|
| `Avg Price` | `AVERAGE(fact_ticket_price[price])` | Q1–Q4 |
| `Median Price` | `MEDIAN(fact_ticket_price[price])` | Q1–Q3 |
| `Price per Minute` | `DIVIDE([Avg Price], AVERAGE(fact_ticket_price[duration_min]))` | Q4 |
| `Class Premium %` | premium vs Turista/Promo baseline | Q2 |
| `Passengers` | `SUM(fact_corridor_quarter[passengers])` | Q5–Q7 |
| `Market Share %` | `DIVIDE([Passengers], CALCULATE([Passengers], ALL(dim_operator)))` | Q5 |
| `Seats Offered` | `SUM(fact_corridor_quarter[seats_offered])` | Q6 |
| `Load Factor %` | `DIVIDE([Passengers], [Seats Offered])` | Q6 |
| `Load Factor YoY Δ` | `[Load Factor %] - CALCULATE([Load Factor %], SAMEPERIODLASTYEAR(dim_date[date]))` | Q6 |
| `Revenue per Pax-km` | revenue / passenger-km | Q7 |
| `Revenue Index (2019=100)` | `[Revenue per Pax-km]` divided by its 2019 value × 100 | Q7 |
| `Services` | `COUNTROWS(fact_service)` | Q8 |

_Column names are provisional and will be confirmed after EDA._
