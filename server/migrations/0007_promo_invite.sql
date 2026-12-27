-- 프로모 코드 · 친구 초대 · 광고성 정보 수신 동의 (server/src/promo.js). Apply with:
--   npx wrangler d1 migrations apply moment-cut --remote
-- Times are milliseconds since the Unix epoch.

-- Promo codes. code_hash = sha256('mc-promo|' + the trimmed, upper-cased code) — the codes never ship in the app.
-- max_uses = how many accounts in total may redeem the code (1 = single use: the first account keeps it).
CREATE TABLE IF NOT EXISTS promo_codes (
  code_hash   TEXT    PRIMARY KEY,
  grant_kind  TEXT    NOT NULL CHECK (grant_kind IN ('pro_lifetime')),
  max_uses    INTEGER NOT NULL DEFAULT 1 CHECK (max_uses > 0),
  uses        INTEGER NOT NULL DEFAULT 0 CHECK (uses >= 0 AND uses <= max_uses),
  active      INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
  label       TEXT    NOT NULL DEFAULT '',                 -- for the owner only, never shown
  created_at  INTEGER NOT NULL
) WITHOUT ROWID;

-- Spencer, 2026-12-27: "PROMOCODE1" and "PROMOCODE2" — 프로 평생 무료, each redeemable once, by one account.
INSERT OR IGNORE INTO promo_codes (code_hash, grant_kind, max_uses, uses, active, label, created_at) VALUES
  ('removed-hash-1', 'pro_lifetime', 1, 0, 1, 'lifetime pro #1', 1798329600000),
  ('removed-hash-2', 'pro_lifetime', 1, 0, 1, 'lifetime pro #2', 1798329600000);

-- Who redeemed what. uid becomes a keyed pseudonym ('del_…') when the account is deleted: the code stays used.
CREATE TABLE IF NOT EXISTS promo_redemptions (
  code_hash   TEXT    NOT NULL,
  uid         TEXT    NOT NULL,
  grant_kind  TEXT    NOT NULL,
  redeemed_at INTEGER NOT NULL,
  PRIMARY KEY (code_hash, uid)
) WITHOUT ROWID;
CREATE UNIQUE INDEX IF NOT EXISTS promo_redemptions_code ON promo_redemptions (code_hash);   -- one account per code
CREATE INDEX IF NOT EXISTS promo_redemptions_uid ON promo_redemptions (uid);

-- One invite code per real account (?invite=<code>).
CREATE TABLE IF NOT EXISTS invite_codes (
  uid         TEXT    PRIMARY KEY,
  code        TEXT    NOT NULL UNIQUE CHECK (length(code) BETWEEN 6 AND 16),
  created_at  INTEGER NOT NULL
) WITHOUT ROWID;

-- One row per invited account (UNIQUE friend_uid: an account is counted once, for one inviter).
CREATE TABLE IF NOT EXISTS invite_claims (
  friend_uid       TEXT    PRIMARY KEY,
  inviter_uid      TEXT    NOT NULL,
  inviter_credits  INTEGER NOT NULL DEFAULT 0,
  friend_credits   INTEGER NOT NULL DEFAULT 0,
  claimed_at       INTEGER NOT NULL
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS invite_claims_inviter ON invite_claims (inviter_uid);

-- 광고성 정보 수신 동의, per channel ('sms' | 'email'), with the time it was given or withdrawn (정보통신망법 제50조).
CREATE TABLE IF NOT EXISTS marketing_consents (
  uid         TEXT    NOT NULL,
  channel     TEXT    NOT NULL CHECK (channel IN ('sms', 'email')),
  opt_in      INTEGER NOT NULL CHECK (opt_in IN (0, 1)),
  changed_at  INTEGER NOT NULL,
  PRIMARY KEY (uid, channel)
) WITHOUT ROWID;
-- The old single "이벤트·새 기능 소식 받기" flag (profiles.marketing_opt_in) counts for both channels.
INSERT OR IGNORE INTO marketing_consents (uid, channel, opt_in, changed_at)
  SELECT uid, 'sms', marketing_opt_in, marketing_opt_at FROM profiles WHERE marketing_opt_at IS NOT NULL;
INSERT OR IGNORE INTO marketing_consents (uid, channel, opt_in, changed_at)
  SELECT uid, 'email', marketing_opt_in, marketing_opt_at FROM profiles WHERE marketing_opt_at IS NOT NULL;
