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
- **AVLO on MAD–VLC and MAD–ALC.** CNMC has AVLO prices from 2022-11 (VLC) and 2023-03 (ALC), but these entries are not in the bridge table (no agreed date yet).

## Limitations
- _e.g. the price data is from 2019 only, which is before Ouigo and Iryo entered the market_
