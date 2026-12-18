CREATE FUNCTION cc_audio_synthesis_request_guard() RETURNS trigger LANGUAGE plpgsql AS $guard$
DECLARE stored active_storage_blobs%ROWTYPE;
BEGIN
  IF TG_OP = 'DELETE' THEN RAISE EXCEPTION 'Institutional synthesis receipts are historical'; END IF;
  PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Synthesis account unavailable'; END IF;
  IF TG_OP = 'INSERT' THEN
    IF NOT EXISTS (SELECT 1 FROM jrc_ai_providers WHERE id = NEW.provider_id AND account_id = NEW.account_id)
      OR NEW.configuration ->> 'provider_id' IS DISTINCT FROM NEW.provider_id::text
      OR NEW.configuration ->> 'adapter' IS DISTINCT FROM 'openai_speech_v1' THEN
      RAISE EXCEPTION 'Synthesis provider account unavailable';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM jrc_contact_center_units units WHERE units.id = NEW.unit_id
      AND units.account_id = NEW.account_id
      AND NULLIF(units.settings ->> 'issuer_company_id', '') IS NOT DISTINCT FROM NEW.scope_snapshot ->> 'issuer_company_id'
      AND NULLIF(units.settings ->> 'business_unit_id', '') IS NOT DISTINCT FROM NEW.scope_snapshot ->> 'business_unit_id') THEN
      RAISE EXCEPTION 'Synthesis corporate origin changed';
    END IF;
    IF NEW.state <> 'processing' OR NEW.blob_id IS NOT NULL OR NEW.saved_version_id IS NOT NULL
      OR NEW.output_sha256 IS NOT NULL OR NEW.byte_size IS NOT NULL OR NEW.provenance <> '{}'::jsonb
      OR NEW.observation <> '{}'::jsonb OR NEW.result_code IS NOT NULL THEN
      RAISE EXCEPTION 'Synthesis starts with one durable unconfirmed request';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM account_users WHERE id = NEW.actor_account_user_id
      AND account_id = NEW.account_id AND user_id = NEW.actor_user_id) THEN
      RAISE EXCEPTION 'Synthesis author account unavailable';
    END IF;
  ELSE
    IF (NEW.id, NEW.account_id, NEW.unit_id, NEW.actor_user_id, NEW.actor_account_user_id,
        NEW.provider_id, NEW.idempotency_key, NEW.input_digest,
        NEW.configuration, NEW.configuration_fingerprint, NEW.scope_snapshot, NEW.created_at)
      IS DISTINCT FROM
       (OLD.id, OLD.account_id, OLD.unit_id, OLD.actor_user_id, OLD.actor_account_user_id,
        OLD.provider_id, OLD.idempotency_key, OLD.input_digest,
        OLD.configuration, OLD.configuration_fingerprint, OLD.scope_snapshot, OLD.created_at) THEN
      RAISE EXCEPTION 'Synthesis request identity and input are immutable';
    END IF;
    IF NEW.input_parameters IS DISTINCT FROM OLD.input_parameters
      AND NOT (NEW.state = 'cancelled' AND NEW.input_parameters = '{}'::jsonb) THEN
      RAISE EXCEPTION 'Synthesis request identity and input are immutable';
    END IF;
    IF NOT (NEW.state = OLD.state
      OR (OLD.state = 'processing' AND NEW.state IN ('ready', 'failed', 'uncertain', 'cancelled'))
      OR (OLD.state = 'ready' AND NEW.state IN ('saved', 'cancelled'))
      OR (OLD.state IN ('failed', 'uncertain') AND NEW.state = 'cancelled')) THEN
      RAISE EXCEPTION 'Synthesis requests cannot be automatically retried';
    END IF;
    IF OLD.state <> 'processing' AND (
      (NEW.output_sha256, NEW.byte_size, NEW.observation) IS DISTINCT FROM (OLD.output_sha256, OLD.byte_size, OLD.observation)
      OR (NEW.provenance IS DISTINCT FROM OLD.provenance
        AND NOT (NEW.state = 'cancelled' AND NEW.provenance = '{}'::jsonb))) THEN
      RAISE EXCEPTION 'Received synthesis identity is immutable';
    END IF;
    IF OLD.state = 'processing' AND NEW.state <> 'ready' AND
      (NEW.output_sha256, NEW.byte_size, NEW.provenance, NEW.observation)
      IS DISTINCT FROM (OLD.output_sha256, OLD.byte_size, OLD.provenance, OLD.observation) THEN
      RAISE EXCEPTION 'Unconfirmed synthesis cannot claim received bytes';
    END IF;
    IF OLD.state IN ('saved', 'cancelled', 'failed', 'uncertain') AND
      (NEW.blob_id, NEW.saved_version_id, NEW.result_code)
      IS DISTINCT FROM (OLD.blob_id, OLD.saved_version_id, OLD.result_code) THEN
      RAISE EXCEPTION 'Terminal synthesis receipt cannot be replaced';
    END IF;
  END IF;
  IF NEW.state = 'ready' THEN
    SELECT * INTO stored FROM active_storage_blobs WHERE id = NEW.blob_id FOR KEY SHARE;
    IF NOT FOUND OR stored.byte_size IS DISTINCT FROM NEW.byte_size
      OR stored.content_type IS DISTINCT FROM 'audio/wav'
      OR NOT cc_institutional_audio_owned(stored.metadata::text)
      OR EXISTS (SELECT 1 FROM active_storage_attachments WHERE blob_id = stored.id) THEN
      RAISE EXCEPTION 'Private synthesis bytes unavailable';
    END IF;
    IF NEW.provenance ->> 'source_kind' IS DISTINCT FROM 'nico_synthesis'
      OR NEW.provenance ->> 'account_id' IS DISTINCT FROM NEW.account_id::text
      OR NEW.provenance ->> 'unit_id' IS DISTINCT FROM NEW.unit_id::text
      OR NEW.provenance ->> 'provider_id' IS DISTINCT FROM NEW.provider_id::text
      OR NEW.provenance ->> 'requested_model' IS DISTINCT FROM NEW.configuration ->> 'model'
      OR NEW.provenance ->> 'source_text' IS DISTINCT FROM NEW.input_parameters ->> 'text'
      OR NEW.provenance ->> 'voice' IS DISTINCT FROM NEW.input_parameters ->> 'voice'
      OR NEW.provenance -> 'speed' IS DISTINCT FROM NEW.input_parameters -> 'speed'
      OR NEW.provenance ->> 'instructions' IS DISTINCT FROM NEW.input_parameters ->> 'instructions'
      OR NEW.provenance ->> 'response_format' IS DISTINCT FROM 'wav'
      OR NEW.provenance ->> 'byte_size' IS DISTINCT FROM NEW.byte_size::text
      OR NEW.provenance ->> 'audio_sha256' IS DISTINCT FROM NEW.output_sha256
      OR NEW.observation ->> 'state' IS DISTINCT FROM 'clean'
      OR NEW.observation ->> 'probe_state' IS DISTINCT FROM 'valid'
      OR NEW.observation ->> 'observed_sha256' IS DISTINCT FROM NEW.output_sha256 THEN
      RAISE EXCEPTION 'Synthesis requires its actual native inspected output';
    END IF;
  END IF;
  IF NEW.state = 'saved' AND NOT EXISTS (
    SELECT 1 FROM jrc_contact_center_audio_synthesis_versions origins
    WHERE origins.audio_synthesis_request_id = NEW.id AND origins.audio_version_id = NEW.saved_version_id
      AND origins.account_id = NEW.account_id AND origins.unit_id = NEW.unit_id
      AND origins.copied_from_version_id IS NULL) THEN
    RAISE EXCEPTION 'Synthesis save requires the exact immutable native version';
  END IF;
  RETURN NEW;
END $guard$;
CREATE TRIGGER cc_audio_synthesis_request_guard BEFORE INSERT OR UPDATE OR DELETE
  ON jrc_contact_center_audio_synthesis_requests FOR EACH ROW EXECUTE FUNCTION cc_audio_synthesis_request_guard();

CREATE FUNCTION cc_audio_synthesis_version_guard() RETURNS trigger LANGUAGE plpgsql AS $guard$
DECLARE request jrc_contact_center_audio_synthesis_requests%ROWTYPE; version jrc_contact_center_audio_versions%ROWTYPE;
BEGIN
  IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Synthesis version origins are immutable'; END IF;
  PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
  SELECT * INTO request FROM jrc_contact_center_audio_synthesis_requests WHERE id = NEW.audio_synthesis_request_id
    AND account_id = NEW.account_id AND unit_id = NEW.unit_id FOR UPDATE;
  IF NOT FOUND OR request.state NOT IN ('ready', 'saved') THEN RAISE EXCEPTION 'Synthesis source unavailable'; END IF;
  SELECT * INTO version FROM jrc_contact_center_audio_versions WHERE id = NEW.audio_version_id
    AND account_id = NEW.account_id AND unit_id = NEW.unit_id;
  IF NOT FOUND OR version.source_kind <> 'nico_synthesis'
    OR version.sha256 IS DISTINCT FROM request.output_sha256 OR version.byte_size IS DISTINCT FROM request.byte_size THEN
    RAISE EXCEPTION 'Synthesis cannot claim another output';
  END IF;
  IF NEW.copied_from_version_id IS NULL THEN
    IF request.state <> 'ready' OR version.created_by_id <> request.actor_user_id THEN
      RAISE EXCEPTION 'Synthesis direct save requires the original authorized actor';
    END IF;
  ELSIF NOT EXISTS (SELECT 1 FROM jrc_contact_center_audio_synthesis_versions source
    WHERE source.audio_version_id = NEW.copied_from_version_id AND source.account_id = NEW.account_id
      AND source.unit_id = NEW.unit_id AND source.audio_synthesis_request_id = request.id) THEN
    RAISE EXCEPTION 'A synthesis copy requires its existing exact source';
  END IF;
  RETURN NEW;
END $guard$;
CREATE TRIGGER cc_audio_synthesis_version_guard BEFORE INSERT OR UPDATE OR DELETE
  ON jrc_contact_center_audio_synthesis_versions FOR EACH ROW EXECUTE FUNCTION cc_audio_synthesis_version_guard();

CREATE FUNCTION cc_audio_synthesis_origin_required() RETURNS trigger LANGUAGE plpgsql AS $guard$
BEGIN
  IF NEW.source_kind = 'nico_synthesis' AND NOT EXISTS (
    SELECT 1 FROM jrc_contact_center_audio_synthesis_versions origins
    WHERE origins.audio_version_id = NEW.id AND origins.account_id = NEW.account_id AND origins.unit_id = NEW.unit_id) THEN
    RAISE EXCEPTION 'Nico audio requires durable synthesis provenance';
  END IF;
  RETURN NEW;
END $guard$;
CREATE CONSTRAINT TRIGGER cc_audio_synthesis_origin_required AFTER INSERT ON jrc_contact_center_audio_versions
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION cc_audio_synthesis_origin_required();
