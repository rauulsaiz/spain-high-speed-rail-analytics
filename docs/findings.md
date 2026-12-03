# Findings

Each finding is written as **Finding → Evidence → Recommendation**, to answer the business question:

> *If you were Renfe in 2026, how would you defend your position in the Madrid–Barcelona corridor?*

---

## Key figures: Renfe pricing in 2019 (Q1–Q4, pre-competition baseline)

Source: `mart.fact_ticket_price` (Kaggle, Apr–Dec 2019, deduplicated). Direct AVE trains, Turista class, unless stated. Medians.

**Q1 Booking curve** (`q1_booking_curve.sql`, Promo fare, index vs 31–60 days = 100)
- MAD–BCN is almost flat: EUR 75.40–85.10 over the whole window. Renfe uses a few fixed price points, with no clear rise near departure.
- MAD–SVQ: 113 from 30 days down to 2 days, 127 at 0–1 days (EUR 47.30 → 60.30).
- MAD–VLC: 115 inside 14 days, 130 at 2–3 days, 146 at 0–1 days (EUR 39.45 → 57.75).

**Q2 Class and fare premium** (`q2_class_fare_premium.sql`, same train and scrape day)
- Preferente vs Turista (Promo): ×1.15 (MAD–BCN +EUR 12.90; SVQ +7.65; VLC +6.05).
- Flexible vs Promo (Turista): ×1.27 on all three routes (MAD–BCN +EUR 22.62).

**Q3 Time of day and weekday** (`q3_peak_pricing.sql`, MAD–BCN, Promo, index vs corridor median = 100)
- Time band: <09h 100 · 09–13h **108** · 14–16h 104 · 17–19h 105 · 20h+ **86**.
- Weekday: Sun 106 · Fri 104 · Mon 104 · Wed 102 · Thu 101 · Tue 99 · Sat **95**.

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

## Limitations
- _e.g. the price data is from 2019 only, which is before Ouigo and Iryo entered the market_
