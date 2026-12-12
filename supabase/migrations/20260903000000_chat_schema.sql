-- Chat schema for real-time student-to-student community chat
-- Migration: 20260903000000_chat_schema.sql

-- 1. chat_channels
CREATE TABLE IF NOT EXISTS chat_channels (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  type TEXT NOT NULL CHECK (type IN ('class', 'project', 'interest', 'general')) DEFAULT 'general',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. chat_channel_members
CREATE TABLE IF NOT EXISTS chat_channel_members (
  channel_id UUID NOT NULL REFERENCES chat_channels(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES students(id) ON DELETE CASCADE,
  joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_read_at TIMESTAMPTZ,
  PRIMARY KEY (channel_id, student_id)
);

-- 3. chat_messages
CREATE TABLE IF NOT EXISTS chat_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  channel_id UUID NOT NULL REFERENCES chat_channels(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES students(id) ON DELETE SET NULL,
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  edited_at TIMESTAMPTZ,
  deleted_at TIMESTAMPTZ
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_chat_messages_channel_id ON chat_messages(channel_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_sender_id ON chat_messages(sender_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_created_at DESC ON chat_messages(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_chat_channel_members_channel_id ON chat_channel_members(channel_id);
CREATE INDEX IF NOT EXISTS idx_chat_channel_members_student_id ON chat_channel_members(student_id);

-- 4. RLS Policies
ALTER TABLE chat_channels ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_channel_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;

-- Members can read channels they belong to
CREATE POLICY IF NOT EXISTS members_read_channels ON chat_channels
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM chat_channel_members
      WHERE chat_channel_members.channel_id = chat_channels.id
        AND chat_channel_members.student_id = auth.uid()
    )
  );

-- Only members can insert members (join)
CREATE POLICY IF NOT EXISTS members_insert_members ON chat_channel_members
  FOR INSERT WITH CHECK (
    student_id = auth.uid()
  );

-- Members can read their own membership
CREATE POLICY IF NOT EXISTS members_read_members ON chat_channel_members
  FOR SELECT USING (student_id = auth.uid());

-- Members can update their own last_read_at
CREATE POLICY IF NOT EXISTS members_update_read ON chat_channel_members
  FOR UPDATE USING (student_id = auth.uid())
  WITH CHECK (student_id = auth.uid());

-- Members can read messages from their channels
CREATE POLICY IF NOT EXISTS members_read_messages ON chat_messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM chat_channel_members
      WHERE chat_channel_members.channel_id = chat_messages.channel_id
        AND chat_channel_members.student_id = auth.uid()
    ) AND chat_messages.deleted_at IS NULL
  );

-- Only sender can edit/delete
CREATE POLICY IF NOT EXISTS sender_edit_delete ON chat_messages
  FOR UPDATE USING (sender_id = auth.uid());
CREATE POLICY IF NOT EXISTS sender_delete ON chat_messages
  FOR DELETE USING (sender_id = auth.uid());

-- Members can insert messages into their channels
CREATE POLICY IF NOT EXISTS members_insert_messages ON chat_messages
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM chat_channel_members
      WHERE chat_channel_members.channel_id = chat_messages.channel_id
        AND chat_channel_members.student_id = auth.uid()
    )
  );

-- 5. Function: mark_channel_read
CREATE OR REPLACE FUNCTION mark_channel_read(p_channel_id UUID, p_user_id UUID)
RETURNS void AS $$
BEGIN
  UPDATE chat_channel_members
  SET last_read_at = now()
  WHERE channel_id = p_channel_id AND student_id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
