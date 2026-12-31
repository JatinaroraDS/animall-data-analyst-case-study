# Animall Data Analyst Case Study

A portfolio case study based on the fictional dataset supplied for a Data Analyst assignment. The work examines signup-to-paid conversion, acquisition efficiency, a paywall A/B test, event-funnel behaviour, and data quality.

## Project files

| File | Description |
|---|---|
| [Assignment brief](Animall_Data_Analyst_Assignment.pdf) | Original case-study instructions |
| [SQL analysis](sql/animall_analysis.sql) | SQLite setup, data preparation, quality checks and analysis queries |
| [Management presentation](animall_management_presentation.pptx) | Executive summary and recommendations |
| [Remaining deliverables archive](animall_remaining_deliverables.zip) | Excel dashboard and methodology/data-quality notes, together with copies of the presentation |
| [Data guide](data/README.md) | Dataset inventory and reproducibility notes |

The ZIP archive contains:
- `animall_monday_dashboard.xlsx`
- `animall_management_presentation.pptx`
- `animall_data_checks_methodology_notes.docx`

## Dataset

The five assignment CSV files are currently stored in the repository root:
- `users.csv`
- `events.csv`
- `payments.csv`
- `paywall_test.csv`
- `marketing_spend.csv`

These are assignment-provided fictional data. Do not add any real customer, personal, confidential, or otherwise restricted information.

## Key findings

- Mature weekly seven-day paid conversion peaked at **8.08%** for the week beginning 19 October 2026 and fell to **3.45%** for the latest mature cohort (week beginning 30 November 2026).
- Across the campaign analysis window, marketing spend was approximately **₹17.02 lakh**, with **2,645** attributed paid users and blended seven-day CAC of approximately **₹644**.
- Referral and Google campaigns were comparatively efficient on seven-day CAC; Meta Buyer was materially more expensive. Influencer Reels generated signup volume but weaker paid conversion.
- Paywall variant B improved paid conversion (**34.14% vs 26.67%**), while variant A generated higher seven-day net revenue per assigned user (**₹120.25 vs ₹96.06**). The experiment therefore does not support shipping B universally on conversion lift alone.

## Definitions and methodology

- A paid user has at least one successful or refunded payment within seven days of signup; refunded transactions count toward paid conversion.
- Net revenue is successful payment value less refunded payment value.
- Internal/test users are excluded from the core conversion analysis.
- Exact duplicate event rows are removed. Payment rows are deduplicated by gateway transaction ID, retaining the earliest record.
- Users with conflicting A/B assignments are excluded from the experiment comparison.
- Payment timestamps are converted from UTC to IST in the SQL.
- Signup cohorts without a complete seven-day observation window are treated as immature and excluded from mature-cohort conclusions.

## Reproducibility

Run the SQL from the repository root so the relative CSV filenames resolve:

```bash
sqlite3 animall.db < sql/animall_analysis.sql
```

The script uses SQLite's `.import` command and expects the five CSV files listed above. Review the SQL and methodology notes before interpreting results.

## Tools

SQLite, SQL, Microsoft Excel, data-quality validation, cohort analysis, campaign economics, A/B test analysis, and management storytelling.

## Caveats

This is a fictional assignment dataset and a descriptive case study, not a production business analysis. Conversion movement does not establish causality. Campaign CAC comparisons are sensitive to attribution, cohort maturity, channel mix, and scale. Budget recommendations should be treated as test hypotheses rather than a proven optimum.

## AI-use disclosure

AI assistance was used to help structure the analysis, draft SQL, check narrative consistency, and prepare supporting deliverables. The author should independently rerun the queries, validate outputs, and be prepared to explain the definitions, assumptions, and calculations.
