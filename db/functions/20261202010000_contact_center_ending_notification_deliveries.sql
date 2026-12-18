-- A durable receipt outlives the user's dismissible native inbox row.
-- It carries no client text, credentials, message body or access grants.
ALTER TABLE jrc_contact_center_ending_notification_deliveries
  ADD CONSTRAINT cc_ending_notification_state CHECK (state::text = ANY (ARRAY['pending'::text, 'failed'::text, 'blocked'::text, 'delivered'::text])),
  ADD CONSTRAINT cc_ending_notification_counter CHECK (attempt_count >= 0 AND lock_version >= 0),
  ADD CONSTRAINT cc_ending_notification_result CHECK (
    result_code IS NULL OR result_code::text = ANY (ARRAY['completed'::text, 'authorization_denied'::text, 'reference_unavailable'::text,
      'recipient_unassigned'::text, 'deactivated'::text, 'operation_unavailable'::text, 'delivery_failure'::text])),
  ADD CONSTRAINT cc_ending_notification_terminal CHECK ((
    (state = 'pending' AND result_code IS NULL AND delivered_at IS NULL
      AND recipient_account_user_id IS NULL AND recipient_user_id IS NULL AND notification_id IS NULL)
    OR (state::text = ANY (ARRAY['failed'::text, 'blocked'::text]) AND result_code IS NOT NULL AND result_code <> 'completed'
      AND attempt_count > 0 AND last_attempted_at IS NOT NULL AND delivered_at IS NULL
      AND recipient_account_user_id IS NULL AND recipient_user_id IS NULL AND notification_id IS NULL)
    OR (state = 'delivered' AND result_code = 'completed' AND attempt_count > 0
      AND last_attempted_at IS NOT NULL AND delivered_at IS NOT NULL
      AND recipient_account_user_id > 0 AND recipient_user_id > 0 AND notification_id > 0)) IS TRUE);

CREATE FUNCTION cc_ending_notification_delivery_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  selected_rule jsonb;
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN
      RETURN OLD;
    END IF;
    RAISE EXCEPTION 'Ending notification delivery receipt is immutable';
  END IF;

  IF TG_OP = 'INSERT' THEN
    SELECT rules.rule INTO selected_rule
    FROM jrc_contact_center_ending_destination_executions execution
    JOIN jrc_contact_center_ending_action_versions version
      ON version.account_id = execution.account_id AND version.id = execution.version_id
    CROSS JOIN LATERAL jsonb_array_elements(version.private_definition->'entries') AS rules(rule)
    WHERE execution.account_id = NEW.account_id AND execution.id = NEW.execution_id
      AND rules.rule->>'code' = execution.rule_code
      AND EXISTS (SELECT 1 FROM jrc_contact_center_ending_destination_outcomes outcome
        WHERE outcome.account_id = execution.account_id AND outcome.execution_id = execution.id
          AND outcome.outcome = 'succeeded');
    IF selected_rule IS NULL OR selected_rule->'notify_owner' IS DISTINCT FROM 'true'::jsonb
      OR selected_rule->'destination_schema_version' IS DISTINCT FROM '2'::jsonb
      OR NEW.state <> 'pending' OR NEW.attempt_count <> 0 OR NEW.lock_version <> 0
      OR NEW.last_attempted_at IS NOT NULL THEN
      RAISE EXCEPTION 'Exact prospective native notification intent required';
    END IF;
    RETURN NEW;
  END IF;

  IF (NEW.id, NEW.account_id, NEW.execution_id, NEW.created_at)
      IS DISTINCT FROM (OLD.id, OLD.account_id, OLD.execution_id, OLD.created_at)
      OR OLD.state = 'delivered' OR (OLD.state = 'blocked' AND OLD.result_code = 'deactivated') THEN
    RAISE EXCEPTION 'Ending notification delivery context or terminal receipt is immutable';
  END IF;
  IF NEW.lock_version <> OLD.lock_version + 1 THEN
    RAISE EXCEPTION 'Exact notification receipt revision required';
  END IF;
  IF OLD.state IN ('failed', 'blocked') THEN
    IF NEW.state <> 'pending' OR NEW.attempt_count <> OLD.attempt_count
      OR NEW.last_attempted_at IS DISTINCT FROM OLD.last_attempted_at THEN
      RAISE EXCEPTION 'Only an explicit pending retry may follow a refused notification';
    END IF;
  ELSIF NEW.state NOT IN ('delivered', 'failed', 'blocked')
    OR NEW.attempt_count <> OLD.attempt_count + 1 OR NEW.last_attempted_at IS NULL
    OR NEW.last_attempted_at < COALESCE(OLD.last_attempted_at, OLD.created_at) THEN
    RAISE EXCEPTION 'A notification attempt requires an independent bounded result';
  END IF;

  IF NEW.state = 'delivered' AND NOT EXISTS (
    SELECT 1 FROM notifications notice
    JOIN account_users member ON member.account_id = notice.account_id AND member.user_id = notice.user_id
    WHERE notice.id = NEW.notification_id AND notice.account_id = NEW.account_id
      AND member.id = NEW.recipient_account_user_id AND member.user_id = NEW.recipient_user_id
      AND notice.notification_type = 12
      AND notice.primary_actor_type = 'JrcContactCenter::EndingDestinationExecution'
      AND notice.primary_actor_id = NEW.execution_id
  ) THEN
    RAISE EXCEPTION 'Exact native inbox effect required for notification receipt';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER cc_ending_notification_delivery_immutable
  BEFORE INSERT OR UPDATE OR DELETE ON jrc_contact_center_ending_notification_deliveries
  FOR EACH ROW EXECUTE FUNCTION cc_ending_notification_delivery_guard();
