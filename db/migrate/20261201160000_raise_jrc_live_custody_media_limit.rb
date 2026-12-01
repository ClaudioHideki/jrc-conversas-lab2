class RaiseJrcLiveCustodyMediaLimit < ActiveRecord::Migration[7.1]
  def up
    execute "SET LOCAL lock_timeout = '1s'"
    execute <<~SQL.squish
      ALTER TABLE jrc_broker_live_receipts
        DROP CONSTRAINT jrc_live_custody,
        ADD CONSTRAINT jrc_live_custody CHECK (
          (state = 'MEDIA_PENDING' AND message_id IS NULL AND blob_id IS NOT NULL AND
           staged_bytes IS NOT NULL AND published_at IS NULL AND octet_length(staged_bytes) BETWEEN 1 AND 20971520)
          OR (state = 'PERSISTED' AND message_id IS NOT NULL AND staged_bytes IS NULL)
        ) NOT VALID
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'Existing staged attachments may exceed 16 MiB'
  end
end
