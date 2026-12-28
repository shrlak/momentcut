-- 생일 Moments · 한 번만 등록 (server/src/birthday.js, server/src/account.js). Apply with:
--   npx wrangler d1 migrations apply moment-cut --remote
-- Times are milliseconds since the Unix epoch.

-- When the birthday was first saved (it can't be changed after that). The first 생일 Moments need it to be at least
-- 30 days old. Birthdays saved before this migration: their profile's last update time (never earlier than the real one).
ALTER TABLE profiles ADD COLUMN birthday_set_at INTEGER;
UPDATE profiles SET birthday_set_at = updated_at WHERE birthday != '' AND birthday_set_at IS NULL;

-- One row per account per year in which 생일 Moments were given (PRIMARY KEY = at most once a year, even when the daily
-- cron and an app open race). run = the cron run ('cron:<date>:…') or 'open:<year>' (an app open) that wrote it; seen_at = when the app showed the toast.
CREATE TABLE IF NOT EXISTS birthday_grants (
  uid         TEXT    NOT NULL,
  year        INTEGER NOT NULL CHECK (year BETWEEN 2000 AND 9999),
  credits     INTEGER NOT NULL CHECK (credits > 0),
  granted_at  INTEGER NOT NULL,
  run         TEXT    NOT NULL,
  seen_at     INTEGER,
  PRIMARY KEY (uid, year)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS birthday_grants_run ON birthday_grants (run);
CREATE INDEX IF NOT EXISTS profiles_birthday_md ON profiles (substr(birthday, 6, 5)) WHERE birthday != '';
