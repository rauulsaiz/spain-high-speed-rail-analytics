# Findings

Each finding is written as **Finding → Evidence → Recommendation**, to answer the business question:

> *If you were Renfe in 2026, how would you defend your position in the Madrid–Barcelona corridor?*

---

## Key figures: Renfe pricing in 2019 (Q1–Q4, pre-competition baseline)

Source: `mart.fact_ticket_price` (Kaggle, Apr–Dec 2019, deduplicated). Direct AVE trains, Turista class, unless stated. Medians.

**Q1 Booking curve** (`q1_booking_curve.sql`). Conclusion: **yield management worked by closing fares**, not by raising the Promo price.
- Promo price itself is nearly flat on MAD–BCN (EUR 75.40–85.10); on SVQ/VLC it rises 13–15 % inside 2–4 weeks and +27 % / +46 % at 0–1 days.
- Train-days with **no Turista Promo on offer**, 31–60 days → 0–1 days: MAD–BCN 31 % → 76 %, MAD–SVQ 21 % → 80 %, MAD–VLC 8 % → 57 %.
- Median cheapest offer per train-day, same buckets: MAD–BCN EUR 85.10 → 107.70 (+27 %), MAD–SVQ 53.40 → 76.30 (+43 %), MAD–VLC 39.45 → 66.55 (+69 %).

**Q2 Class and fare premium** (`q2_class_fare_premium.sql`, same train and scrape day)
- Preferente vs Turista (Promo): ×1.15 (MAD–BCN +EUR 12.90; SVQ +7.65; VLC +6.05).
- Flexible vs Promo (Turista): ×1.27 on all three routes (MAD–BCN +EUR 22.62).

**Q3 Time of day and weekday** (`q3_peak_pricing.sql`, MAD–BCN, Promo, index vs corridor median = 100)
- Time band: <09h 100 · 09–13h **108** · 14–16h 104 · 17–19h 105 · 20h+ **86**.
- Weekday: Sun 106 · Fri 104 · Mon 104 · Wed 102 · Thu 101 · Tue 99 · Sat **95**.
- Excluding Semana Santa 2019 (18–22 April, `dim_date.is_easter`) changes nothing (largest move: Sunday 105.7 → 105.8).

**Q4 Price per minute** (`q4_price_per_minute.sql`, all corridors, EUR/min)
- Promo: AVE-TGV 0.43 · AVE 0.40 · AV City 0.26 · Intercity 0.20 · Alvia 0.20.
- Flexible: AVE-TGV 0.60 · AVE 0.59 · Alvia 0.41 · Intercity 0.38 · AV City 0.36.
- MAD–BCN: AVE Promo EUR 0.46/min (median 165 min, EUR 78.80); Flexible EUR 0.63/min.

Caveat: each Kaggle row is one class/fare offer recorded at its own instant (no two offers share a scrape timestamp), so the class and fare pairs in Q2 are matched by scrape day, not by scrape instant.

---

## Key figures: the market after liberalisation (Q5–Q8)

Sources: CNMC (`fact_corridor_quarter`, `fact_corridor_revenue_quarter`, `fact_price_month`), MERITS timetables Aug–Dec 2026 (`fact_service`). Entry dates: `mart.bridge_operator_corridor_entry`. "Last 4Q" = 2025T3–2026T2.

**Q5 Market share** (`q5_market_share.sql`, passengers)
- MAD–BCN, last 4Q: Renfe **59.6 %** · Iryo 23.5 % · Ouigo 16.8 %. Renfe share by year: 79 % (2021, Ouigo + AVLO) → 72 % (2022) → 58 % (2023, + Iryo) → 60 % (2024–2026).
- MAD–BCN market +62 % vs 2019; Renfe passengers −3 %.
- Renfe share, last 4Q: VLC 52.2 % · BCN 59.6 % · SVQ 64.1 % · ALC 64.6 % · AGP 68.3 %. MAD–ALC: Renfe 64.6 % · Ouigo 31.5 % · Others (Iryo) 4.0 %. Market growth vs 2019: ALC +146 %, VLC +126 %, AGP +55 %, SVQ +51 %.

**Q6 Load factor** (`q6_load_factor.sql`, passenger-km / seat-km, last 4Q vs 2019)
- MAD–BCN: Renfe 79.0 % (2019: 78.3 %) · Ouigo **88.0 %** · Iryo 68.6 %.
- Renfe falls on VLC (77.5 → 70.6 %) and ALC (76.6 → 67.5 %); Iryo is at 62–69 % on every corridor.

**Q7 Prices vs Renfe 2019 and revenue per passenger-km** (`q7_revenue_index.sql`, Apr–Sep, VAT included)
- Renfe 2019 base (AVE Turista Promo, CNMC method): MAD–BCN EUR 78.96 · SVQ 52.29 · VLC 43.09.
- MAD–BCN index (2019 = 100), 2023 → 2025 → 2026 (Apr–Jun): AVE 82 → 92 → 91 · AVLO 56 → 65 → – · Iryo 55 → 76 → 79 · Ouigo 51 → 65 → 67 · market 67 → 81 → 84.
- MAD–SVQ 2025: AVE 96, Iryo 82, AVLO 73, Ouigo 64. MAD–VLC 2025: AVE 84, Iryo 64, AVLO 56, Ouigo 55.
- Málaga and Alicante (no 2019 base), 2025 EUR: AGP AVE 49.70 / Ouigo 34.67; ALC AVE 41.48 / AVLO 31.50 / Ouigo 29.66 / Others (Iryo) 31.38.
- Revenue per passenger-km (2019 = 100): MAD–BCN 72 (2021) → **62 (2023)** → 75 (2025) → 73 (H1 2026). 2025: SVQ 77, AGP 73, ALC 69, VLC 60.

**Q8 Seat supply by time band** (`q8_supply_gaps.sql`, MERITS, seats per day weighted by estimated seats per train)
- MAD–BCN, both directions, ~42,000 seats/day: Renfe 54 % · Iryo 29 % · Ouigo 16 %.
- Renfe share by band: <09h 55 % · 09–13h 51 % · 14–16h **64 %** · 17–19h 59 % · 20h+ **29 %** (Ouigo 56 % of the late seats).
- Seat share vs train share on MAD–BCN: Ouigo 16.3 % vs 11.9 %, Renfe 54.4 % vs 58.6 %.

---

## Finding 1: _title_

**Finding**
_One sentence: what is happening._

**Evidence**
- Query: `sql/04_analysis/qX_....sql`
- Key numbers: _…_
- Visual: `docs/img/…png`

**Recommendation**
_What Renfe should do, and the expected impact._

---

## Finding 2: _title_

**Finding**

**Evidence**

**Recommendation**

---

## Finding 3: _title_

**Finding**

**Evidence**

**Recommendation**

---

## Data notes

- **AVLO MAD–BCN exit.** Wikipedia gives 2025-09-08 as AVLO's last day on Madrid–Barcelona (stored as `exit_date` in `mart.bridge_operator_corridor_entry`). CNMC ds24410 still publishes an AVLO MAD–BCN price for **2025-10** (EUR 49.07) and nothing after. Either a few AVLO trains ran into October, or the CNMC captured sales of trains already scheduled. The exit is kept at 2025-09-08; October 2025 AVLO prices are read with care.
- **AVLO on MAD–VLC and MAD–ALC.** Entry dates: VLC 2022-02-21 (El Independiente), ALC 2023-03-27 (Forbes / Europa Press; Wikipedia gives 2023-03-28). CNMC price series start in Nov 2022 because that is when CNMC began collecting prices; the first CNMC month is not an entry date.
- **Iryo on MAD–ALC** is marginal: 4.0 % of CNMC passengers (last 4Q) and 1.5 % of MERITS trains (Aug–Dec 2026). It stays in totals and shares, but per-operator views of that corridor show it as **"Others"** (`operator_group = 'OTHERS'` in Q5/Q7), and its behaviour is not analysed. Ouigo is the real competitor there (31.5 %).

## Limitations
- _e.g. the price data is from 2019 only, which is before Ouigo and Iryo entered the market_
