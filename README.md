# Animall Data Analyst Case Study

A portfolio case study built from the fictional dataset supplied for a Data Analyst assignment. The analysis covers signup-to-paid conversion, acquisition efficiency, a paywall A/B test, event-funnel behaviour, and data-quality checks.

## Repository contents

- `sql/animall_analysis.sql` — SQLite setup, cleaning views, and analysis queries.
- `dashboard/` — Excel dashboard deliverable (to be added).
- `presentation/` — management presentation (to be added).
- `documentation/` — methodology and data-quality notes (to be added).
- `data/README.md` — instructions for placing the source CSVs locally. The assignment data is intentionally not included.

## Key findings

- Mature weekly seven-day paid conversion peaked at **8.08%** for the week beginning 19 October 2026 and fell to **3.45%** for the latest mature cohort (week beginning 30 November 2026).
- Across the campaign analysis window, marketing spend was approximately **₹17.02 lakh**, with **2,645** attributed paid users and blended seven-day CAC of approximately **₹644**.
- Referral and Google campaigns were comparatively efficient on seven-day CAC; Meta Buyer was materially more expensive. Influencer Reels generated signup volume but weaker paid conversion.
- Paywall variant B improved paid conversion (34.14% vs 26.67%), while variant A generated higher seven-day net revenue per assigned user (₹120.25 vs ₹96.06). The experiment therefore does not support shipping B universally on conversion lift alone.

## Definitions and methodology

- A paid user has at least one successful or refunded payment within seven days of signup; refunded transactions count toward paid conversion.
- Net revenue is successful payment value less refunded payment value.
- Internal/test users are excluded from the core conversion analysis.
- Exact duplicate event rows are removed. Payment rows are deduplicated by gateway transaction ID, retaining the earliest record.
- Users with conflicting A/B assignments are excluded from the experiment comparison.
- Payment timestamps are converted from UTC to IST in the SQL.
- The latest signup cohorts without a complete seven-day observation window are treated as immature and excluded from mature-cohort conclusions.

## Tools

SQLite, SQL, Microsoft Excel, data-quality validation, cohort analysis, campaign economics, A/B test analysis, and management storytelling.

## Important caveats

This is a fictional assignment dataset and a descriptive case study, not a production business analysis. Conversion movement does not establish causality. Campaign CAC comparisons are sensitive to attribution, cohort maturity, channel mix, and scale. The proposed budget allocation should be treated as a test plan rather than a proven optimum.

## Reproducibility

1. Obtain the five assignment CSV files through the authorized assignment source.
2. Place them in the same directory as the SQL script using the filenames documented in `data/README.md`.
3. Run the script with SQLite 3.37+:
   ```bash
   sqlite3 animall.db < sql/animall_analysis.sql
   ```

## AI-use disclosure

AI assistance was used to help structure the analysis, draft SQL, check narrative consistency, and prepare supporting deliverables. The author should independently rerun the queries, validate the outputs, and be prepared to explain the definitions, assumptions, and calculations.

---
*Prepared as an interview and portfolio case study.*
