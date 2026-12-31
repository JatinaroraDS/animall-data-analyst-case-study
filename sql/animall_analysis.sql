-- Database: SQLite 3.37+ (run with: sqlite3 animall.db < animall_analysis.sql)
-- Run this file from the directory containing users.csv, events.csv, payments.csv,
-- paywall_test.csv and marketing_spend.csv.
-- All timestamps in users/events/test are IST. Payment timestamps are UTC and
-- are converted to IST using SQLite's +05:30 modifier.

.bail on
.headers on
.mode csv

DROP TABLE IF EXISTS users_raw;
DROP TABLE IF EXISTS events_raw;
DROP TABLE IF EXISTS payments_raw;
DROP TABLE IF EXISTS paywall_test_raw;
DROP TABLE IF EXISTS marketing_spend_raw;

CREATE TABLE users_raw (
  user_id INTEGER, signup_at TEXT, state TEXT, device_ram_tier TEXT,
  acquisition_channel TEXT, campaign_id TEXT, is_internal INTEGER
);
CREATE TABLE events_raw (
  event_id INTEGER, user_id INTEGER, event_ts TEXT, event_name TEXT, app_version TEXT
);
CREATE TABLE payments_raw (
  payment_id INTEGER, gateway_txn_id TEXT, user_id INTEGER, created_at_utc TEXT,
  plan TEXT, amount_inr REAL, status TEXT, app_version TEXT
);
CREATE TABLE paywall_test_raw (
  user_id INTEGER, variant TEXT, assigned_at TEXT
);
CREATE TABLE marketing_spend_raw (
  date TEXT, channel TEXT, campaign_id TEXT, spend_inr REAL,
  impressions INTEGER, clicks INTEGER, platform_installs INTEGER
);

.import --csv --skip 1 users.csv users_raw
.import --csv --skip 1 events.csv events_raw
.import --csv --skip 1 payments.csv payments_raw
.import --csv --skip 1 paywall_test.csv paywall_test_raw
.import --csv --skip 1 marketing_spend.csv marketing_spend_raw

-- Normalised views. Exact duplicate event rows are removed.
DROP VIEW IF EXISTS users_clean;
CREATE VIEW users_clean AS
SELECT user_id, signup_at, COALESCE(NULLIF(TRIM(state),''),'Unknown') AS state,
       device_ram_tier, acquisition_channel, campaign_id, is_internal
FROM users_raw;

DROP VIEW IF EXISTS events_clean;
CREATE VIEW events_clean AS
SELECT DISTINCT event_id, user_id, event_ts, event_name, app_version
FROM events_raw;

-- One gateway transaction is counted once. Earliest payment row is retained.
DROP VIEW IF EXISTS payments_dedup;
CREATE VIEW payments_dedup AS
WITH ranked AS (
  SELECT p.*,
         ROW_NUMBER() OVER (
           PARTITION BY gateway_txn_id
           ORDER BY datetime(created_at_utc), payment_id
         ) AS rn
  FROM payments_raw p
)
SELECT payment_id, gateway_txn_id, user_id,
       datetime(created_at_utc, '+5 hours', '+30 minutes') AS payment_ist,
       plan, amount_inr, status, app_version
FROM ranked WHERE rn = 1;

-- 1) Data-quality summary
SELECT 'users_raw_rows' AS check_name, COUNT(*) AS check_value FROM users_raw
UNION ALL SELECT 'internal_users', COUNT(*) FROM users_clean WHERE is_internal = 1
UNION ALL SELECT 'missing_state_users', COUNT(*) FROM users_raw WHERE state IS NULL OR TRIM(state) = ''
UNION ALL SELECT 'event_raw_rows', COUNT(*) FROM events_raw
UNION ALL SELECT 'event_distinct_rows', COUNT(*) FROM events_clean
UNION ALL SELECT 'duplicate_event_rows_removed', (SELECT COUNT(*) FROM events_raw) - (SELECT COUNT(*) FROM events_clean)
UNION ALL SELECT 'payment_raw_rows', COUNT(*) FROM payments_raw
UNION ALL SELECT 'deduplicated_payment_rows', COUNT(*) FROM payments_dedup
UNION ALL SELECT 'duplicate_gateway_rows_removed', (SELECT COUNT(*) FROM payments_raw) - (SELECT COUNT(*) FROM payments_dedup)
UNION ALL SELECT 'unique_test_users', COUNT(DISTINCT user_id) FROM paywall_test_raw
UNION ALL SELECT 'test_users_with_multiple_variants',
  (SELECT COUNT(*) FROM (SELECT user_id FROM paywall_test_raw GROUP BY user_id HAVING COUNT(DISTINCT variant) > 1));

-- 2) Signup cohort conversion: seven-day paid-user conversion.
-- Paid means at least one success or refunded transaction. Internal users excluded.
WITH cohort_users AS (
  SELECT user_id, date(signup_at) AS signup_date,
         date(signup_at, 'weekday 1', '-7 days') AS monday
  FROM users_clean
  WHERE is_internal = 0
),
paid_within_7d AS (
  SELECT DISTINCT u.user_id
  FROM users_clean u
  JOIN payments_dedup p ON p.user_id = u.user_id
  WHERE u.is_internal = 0
    AND p.status IN ('success','refunded')
    AND p.payment_ist >= u.signup_at
    AND p.payment_ist < datetime(u.signup_at, '+7 days')
)
SELECT c.monday AS signup_week_monday,
       COUNT(*) AS signups,
       COUNT(p.user_id) AS paid_users_7d,
       ROUND(100.0 * COUNT(p.user_id) / COUNT(*), 2) AS conversion_pct
FROM cohort_users c
LEFT JOIN paid_within_7d p ON p.user_id = c.user_id
GROUP BY c.monday
ORDER BY c.monday;

-- 3) Seven-day conversion by acquisition channel for the same mature window.
-- Excludes the latest seven calendar days of the export (cutoff 2026-12-03).
WITH eligible AS (
  SELECT * FROM users_clean
  WHERE is_internal = 0 AND date(signup_at) < '2026-12-03'
),
paid AS (
  SELECT DISTINCT u.user_id
  FROM eligible u JOIN payments_dedup p ON p.user_id = u.user_id
  WHERE p.status IN ('success','refunded')
    AND p.payment_ist >= u.signup_at
    AND p.payment_ist < datetime(u.signup_at, '+7 days')
)
SELECT u.acquisition_channel, COUNT(*) AS signups,
       COUNT(p.user_id) AS paid_users_7d,
       ROUND(100.0 * COUNT(p.user_id) / COUNT(*), 2) AS conversion_pct
FROM eligible u LEFT JOIN paid p ON p.user_id = u.user_id
GROUP BY u.acquisition_channel
ORDER BY u.acquisition_channel;

-- 4) Marketing campaign economics. Spend and platform installs are aggregated
-- over 2026-09-10 through 2026-12-02. Paid users are attributed by users.campaign_id
-- and have a successful/refunded payment within seven days of signup.
WITH spend AS (
  SELECT channel, campaign_id, SUM(spend_inr) AS spend_inr,
         SUM(platform_installs) AS platform_installs
  FROM marketing_spend_raw
  WHERE date >= '2026-09-10' AND date < '2026-12-03'
  GROUP BY channel, campaign_id
),
eligible AS (
  SELECT * FROM users_clean
  WHERE is_internal = 0 AND date(signup_at) < '2026-12-03'
),
paid AS (
  SELECT DISTINCT u.user_id, u.acquisition_channel, u.campaign_id
  FROM eligible u JOIN payments_dedup p ON p.user_id = u.user_id
  WHERE p.status IN ('success','refunded')
    AND p.payment_ist >= u.signup_at
    AND p.payment_ist < datetime(u.signup_at, '+7 days')
),
acq AS (
  SELECT acquisition_channel AS channel, campaign_id,
         COUNT(*) AS attributed_signups
  FROM eligible
  WHERE campaign_id IS NOT NULL AND TRIM(campaign_id) <> ''
  GROUP BY acquisition_channel, campaign_id
),
paid_campaign AS (
  SELECT acquisition_channel AS channel, campaign_id,
         COUNT(*) AS paid_users_7d
  FROM paid
  WHERE campaign_id IS NOT NULL AND TRIM(campaign_id) <> ''
  GROUP BY acquisition_channel, campaign_id
)
SELECT s.channel, s.campaign_id, ROUND(s.spend_inr,2) AS spend_inr,
       s.platform_installs, COALESCE(a.attributed_signups,0) AS attributed_signups,
       COALESCE(pc.paid_users_7d,0) AS paid_users_7d,
       ROUND(s.spend_inr / NULLIF(s.platform_installs,0),2) AS platform_cpi,
       ROUND(s.spend_inr / NULLIF(pc.paid_users_7d,0),2) AS seven_day_cac
FROM spend s
LEFT JOIN acq a ON a.channel=s.channel AND a.campaign_id=s.campaign_id
LEFT JOIN paid_campaign pc ON pc.channel=s.channel AND pc.campaign_id=s.campaign_id
ORDER BY s.channel, s.campaign_id;

-- 5) Paywall experiment. Exclude users assigned to more than one variant.
-- Earliest assignment is used for single-variant users. Seven-day payment window.
WITH user_assignments AS (
  SELECT user_id, MIN(assigned_at) AS assigned_at,
         MIN(variant) AS variant
  FROM paywall_test_raw
  GROUP BY user_id
  HAVING COUNT(DISTINCT variant) = 1
),
experiment_payments AS (
  SELECT a.user_id, a.variant,
         MAX(CASE WHEN p.status IN ('success','refunded') THEN 1 ELSE 0 END) AS paid_7d,
         SUM(CASE WHEN p.status='success' THEN p.amount_inr
                  WHEN p.status='refunded' THEN -p.amount_inr ELSE 0 END) AS net_revenue_7d
  FROM user_assignments a
  LEFT JOIN payments_dedup p
    ON p.user_id=a.user_id
   AND p.payment_ist >= a.assigned_at
   AND p.payment_ist < datetime(a.assigned_at, '+7 days')
  GROUP BY a.user_id, a.variant
)
SELECT variant, COUNT(*) AS assigned_users,
       SUM(paid_7d) AS paid_users_7d,
       ROUND(100.0 * SUM(paid_7d) / COUNT(*),2) AS paid_conversion_pct,
       ROUND(SUM(net_revenue_7d),2) AS net_revenue_7d,
       ROUND(SUM(net_revenue_7d) / COUNT(*),2) AS revenue_per_assigned_user
FROM experiment_payments
GROUP BY variant
ORDER BY variant;

-- 6) Event funnel: distinct users reaching each event within seven days of signup.
WITH eligible AS (
  SELECT user_id, signup_at
  FROM users_clean WHERE is_internal=0 AND date(signup_at) < '2026-12-03'
),
funnel AS (
  SELECT u.user_id,
         MAX(CASE WHEN e.event_name='view_listing' THEN 1 ELSE 0 END) AS viewed_listing,
         MAX(CASE WHEN e.event_name='contact_seller' THEN 1 ELSE 0 END) AS contacted_seller,
         MAX(CASE WHEN e.event_name='paywall_view' THEN 1 ELSE 0 END) AS viewed_paywall,
         MAX(CASE WHEN e.event_name='payment_start' THEN 1 ELSE 0 END) AS started_payment
  FROM eligible u LEFT JOIN events_clean e
    ON e.user_id=u.user_id
   AND e.event_ts >= u.signup_at
   AND e.event_ts < datetime(u.signup_at, '+7 days')
  GROUP BY u.user_id
)
SELECT COUNT(*) AS signups,
       SUM(viewed_listing) AS listing_users,
       SUM(contacted_seller) AS contact_users,
       SUM(viewed_paywall) AS paywall_users,
       SUM(started_payment) AS payment_start_users
FROM funnel;

-- 7) App-version event distribution (descriptive; not causal).
SELECT app_version, event_name, COUNT(DISTINCT user_id) AS users,
       COUNT(*) AS deduplicated_events
FROM events_clean
GROUP BY app_version, event_name
ORDER BY app_version, event_name;