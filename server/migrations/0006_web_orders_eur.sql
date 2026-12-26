-- 웹 결제: prices in euros too (Europe sees and pays in EUR; js/config.js MC_REGION, server/src/billing.js CURRENCIES).
-- SQLite can't change a CHECK constraint in place, so web_orders is rebuilt with currency IN ('krw', 'usd', 'eur').
-- Nothing references web_orders. Apply with: npx wrangler d1 migrations apply moment-cut --remote
-- Also records the new products in the column comment: basic_monthly | pro_monthly (subscriptions), pass_event_7d, custom_frame.
CREATE TABLE web_orders_v2 (
  id               TEXT    PRIMARY KEY,                                           -- 'w_' + random
  uid              TEXT    NOT NULL,
  product_id       TEXT    NOT NULL,                                              -- basic_monthly | pro_monthly | pass_event_7d | custom_frame (+ old ids)
  kind             TEXT    NOT NULL CHECK (kind IN ('pass', 'frame', 'sub')),
  price            INTEGER NOT NULL CHECK (price > 0),                            -- minor units: KRW won, USD / EUR cents
  currency         TEXT    NOT NULL CHECK (currency IN ('krw', 'usd', 'eur')),
  status           TEXT    NOT NULL CHECK (status IN ('pending', 'paid', 'expired', 'failed', 'refunded')),
  livemode         INTEGER NOT NULL DEFAULT 0,
  session_id       TEXT    UNIQUE,                                                -- cs_…
  payment_ref      TEXT,                                                          -- pi_… (payments)
  subscription_id  TEXT,                                                          -- sub_… (월 구독)
  created_at       INTEGER NOT NULL,
  paid_at          INTEGER,
  refunded_at      INTEGER
);
INSERT INTO web_orders_v2 (id, uid, product_id, kind, price, currency, status, livemode, session_id, payment_ref, subscription_id, created_at, paid_at, refunded_at)
  SELECT id, uid, product_id, kind, price, currency, status, livemode, session_id, payment_ref, subscription_id, created_at, paid_at, refunded_at FROM web_orders;
DROP TABLE web_orders;
ALTER TABLE web_orders_v2 RENAME TO web_orders;
CREATE INDEX IF NOT EXISTS web_orders_uid ON web_orders (uid, created_at);
CREATE INDEX IF NOT EXISTS web_orders_payment ON web_orders (payment_ref);
