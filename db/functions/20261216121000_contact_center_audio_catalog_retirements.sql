-- Separate prospective guards preserve all historical audio functions and schema receipts.
CREATE FUNCTION cc_audio_catalog_retirement_guard() RETURNS trigger LANGUAGE plpgsql AS $guard$
BEGIN
  IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Audio catalogue retirement history is immutable'; END IF;
  PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Audio catalogue account unavailable'; END IF;
  PERFORM 1 FROM jrc_contact_center_audio_assets
    WHERE id = NEW.audio_asset_id AND account_id = NEW.account_id AND unit_id = NEW.unit_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Audio catalogue asset origin unavailable'; END IF;
  IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id = NEW.account_id AND user_id = NEW.created_by_id) THEN
    RAISE EXCEPTION 'Audio catalogue actor account unavailable';
  END IF;
  RETURN NEW;
END $guard$;
CREATE TRIGGER cc_audio_catalog_retirement_guard
  BEFORE INSERT OR UPDATE OR DELETE ON jrc_contact_center_audio_catalog_retirements
  FOR EACH ROW EXECUTE FUNCTION cc_audio_catalog_retirement_guard();

CREATE FUNCTION cc_audio_catalog_version_guard() RETURNS trigger LANGUAGE plpgsql AS $guard$
BEGIN
  PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
  IF EXISTS (SELECT 1 FROM jrc_contact_center_audio_catalog_retirements
    WHERE account_id = NEW.account_id AND unit_id = NEW.unit_id AND audio_asset_id = NEW.audio_asset_id) THEN
    RAISE EXCEPTION 'A retired catalogue asset cannot receive new audio versions';
  END IF;
  RETURN NEW;
END $guard$;
CREATE TRIGGER cc_audio_catalog_version_guard
  BEFORE INSERT ON jrc_contact_center_audio_versions
  FOR EACH ROW EXECUTE FUNCTION cc_audio_catalog_version_guard();
