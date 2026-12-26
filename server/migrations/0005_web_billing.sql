-- 웹 결제 (server/src/billing.js): 7일 이용권, 내 프레임, Moment Cut 플러스 월 구독 — Stripe Checkout, per Firebase uid.
-- Apply with: npx wrangler d1 migrations apply moment-cut --remote
-- Rows are written only by the Worker after it has seen the payment itself (signed webhook or a server-side GET).
-- Times are milliseconds since the Unix epoch. Records of payments stay 5 years (전자상거래법 시행령 제6조); on account
-- deletion the uid is replaced by a keyed pseudonym (account.js anonId).

-- One row per Checkout Session we create.
CREATE TABLE IF NOT EXISTS web_orders (
  id               TEXT    PRIMARY KEY,                                           -- 'w_' + random
  uid              TEXT    NOT NULL,
  product_id       TEXT    NOT NULL,                                              -- pass_basic_7d | … | custom_frame | plus_monthly
  kind             TEXT    NOT NULL CHECK (kind IN ('pass', 'frame', 'sub')),
  price            INTEGER NOT NULL CHECK (price > 0),                            -- minor units: KRW won, USD cents
  currency         TEXT    NOT NULL CHECK (currency IN ('krw', 'usd')),
  status           TEXT    NOT NULL CHECK (status IN ('pending', 'paid', 'expired', 'failed', 'refunded')),
  livemode         INTEGER NOT NULL DEFAULT 0,
  session_id       TEXT    UNIQUE,                                                -- cs_…
  payment_ref      TEXT,                                                          -- pi_… (payments)
  subscription_id  TEXT,                                                          -- sub_… (플러스)
  created_at       INTEGER NOT NULL,
  paid_at          INTEGER,
  refunded_at      INTEGER
);
CREATE INDEX IF NOT EXISTS web_orders_uid ON web_orders (uid, created_at);
CREATE INDEX IF NOT EXISTS web_orders_payment ON web_orders (payment_ref);

-- Moment Cut 플러스: the Stripe subscription as last read from Stripe (GET /v1/subscriptions/<id>).
CREATE TABLE IF NOT EXISTS web_subscriptions (
  id                    TEXT    PRIMARY KEY,                                      -- sub_…
  uid                   TEXT    NOT NULL,
  product_id            TEXT    NOT NULL,
  customer_id           TEXT    NOT NULL,
  status                TEXT    NOT NULL,                                         -- Stripe status: active, past_due, canceled, …
  current_period_end    INTEGER,
  cancel_at_period_end  INTEGER NOT NULL DEFAULT 0,
  livemode              INTEGER NOT NULL DEFAULT 0,
  updated_at            INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS web_subscriptions_uid ON web_subscriptions (uid);

-- One Stripe Customer per Firebase uid (Checkout, the Customer Portal).
CREATE TABLE IF NOT EXISTS stripe_customers (
  uid          TEXT    PRIMARY KEY,
  customer_id  TEXT    NOT NULL UNIQUE,
  livemode     INTEGER NOT NULL DEFAULT 0,
  created_at   INTEGER NOT NULL
) WITHOUT ROWID;

-- Small server settings (the Customer Portal configuration id created through the API).
CREATE TABLE IF NOT EXISTS billing_settings (
  k  TEXT PRIMARY KEY,
  v  TEXT NOT NULL
) WITHOUT ROWID;
