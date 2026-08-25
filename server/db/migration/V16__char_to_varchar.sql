-- Hibernate ddl-auto=validate 将 String 映射为 varchar，与 PG CHAR(bpchar) 不兼容
ALTER TABLE locations
  ALTER COLUMN country_code TYPE VARCHAR(2);

ALTER TABLE profiles
  ALTER COLUMN phone_country_code TYPE VARCHAR(2);

ALTER TABLE travel_albums
  ALTER COLUMN color_hex TYPE VARCHAR(7);

ALTER TABLE subscription_payments
  ALTER COLUMN currency TYPE VARCHAR(3);
