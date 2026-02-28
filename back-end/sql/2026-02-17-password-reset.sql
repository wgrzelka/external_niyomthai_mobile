BEGIN;

CREATE TABLE IF NOT EXISTS mobile_customer_password_reset (
  id           BIGSERIAL PRIMARY KEY,
  customer_id  BIGINT NOT NULL
    REFERENCES mobile_customer(id) ON DELETE CASCADE,

  token_hash   TEXT NOT NULL,
  expires_at   TIMESTAMPTZ NOT NULL,
  used_at      TIMESTAMPTZ NULL,

  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS ux_mobile_pwd_reset_customer_active
  ON mobile_customer_password_reset (customer_id)
  WHERE used_at IS NULL;

CREATE INDEX IF NOT EXISTS ix_mobile_pwd_reset_expires
  ON mobile_customer_password_reset (expires_at);

COMMIT;
