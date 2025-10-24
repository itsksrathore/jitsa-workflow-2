-- =====================================================
-- PROJECT SHARING TABLES FOR SUPABASE
-- =====================================================
-- This script creates tables for project sharing feature
-- Run this in Supabase SQL Editor
-- =====================================================

-- Drop existing tables if they exist (careful in production!)
DROP TABLE IF EXISTS project_share_access_logs CASCADE;
DROP TABLE IF EXISTS project_chat_members CASCADE;
DROP TABLE IF EXISTS project_shares CASCADE;

-- =====================================================
-- 1. PROJECT_SHARES TABLE
-- =====================================================
CREATE TABLE project_shares (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  shared_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  shared_with_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  share_token TEXT NOT NULL UNIQUE,
  access_level TEXT NOT NULL CHECK (access_level IN ('view', 'edit', 'chat', 'admin', 'owner')),
  is_active BOOLEAN NOT NULL DEFAULT true,
  expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Create indexes for better performance
CREATE INDEX idx_project_shares_project_id ON project_shares(project_id);
CREATE INDEX idx_project_shares_share_token ON project_shares(share_token);
CREATE INDEX idx_project_shares_shared_by ON project_shares(shared_by);
CREATE INDEX idx_project_shares_shared_with ON project_shares(shared_with_user_id);

-- Enable RLS
ALTER TABLE project_shares ENABLE ROW LEVEL SECURITY;

-- RLS Policies for project_shares
-- Allow users to see shares they created
CREATE POLICY "Users can view their own shares"
  ON project_shares FOR SELECT
  USING (auth.uid() = shared_by);

-- Allow users to create shares for their projects
CREATE POLICY "Users can create shares for their projects"
  ON project_shares FOR INSERT
  WITH CHECK (
    auth.uid() = shared_by AND
    EXISTS (
      SELECT 1 FROM projects
      WHERE id = project_shares.project_id
      AND (creator_id = auth.uid() OR created_by = auth.uid())
    )
  );

-- Allow users to update their own shares
CREATE POLICY "Users can update their own shares"
  ON project_shares FOR UPDATE
  USING (auth.uid() = shared_by)
  WITH CHECK (auth.uid() = shared_by);

-- Allow users to delete their own shares
CREATE POLICY "Users can delete their own shares"
  ON project_shares FOR DELETE
  USING (auth.uid() = shared_by);

-- Allow public read access by share_token (for unauthenticated users)
CREATE POLICY "Public can view active shares by token"
  ON project_shares FOR SELECT
  USING (is_active = true);

-- =====================================================
-- 2. PROJECT_SHARE_ACCESS_LOGS TABLE
-- =====================================================
CREATE TABLE project_share_access_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  share_id UUID NOT NULL REFERENCES project_shares(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  guest_identifier TEXT,
  accessed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  user_agent TEXT,
  ip_address TEXT
);

-- Create index
CREATE INDEX idx_access_logs_share_id ON project_share_access_logs(share_id);
CREATE INDEX idx_access_logs_user_id ON project_share_access_logs(user_id);

-- Enable RLS
ALTER TABLE project_share_access_logs ENABLE ROW LEVEL SECURITY;

-- RLS Policies for access logs
-- Allow share owners to view access logs
CREATE POLICY "Share owners can view access logs"
  ON project_share_access_logs FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM project_shares
      WHERE id = project_share_access_logs.share_id
      AND shared_by = auth.uid()
    )
  );

-- Allow anyone to insert access logs (for tracking)
CREATE POLICY "Anyone can insert access logs"
  ON project_share_access_logs FOR INSERT
  WITH CHECK (true);

-- =====================================================
-- 3. PROJECT_CHAT_MEMBERS TABLE
-- =====================================================
CREATE TABLE project_chat_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  guest_name TEXT,
  share_id UUID REFERENCES project_shares(id) ON DELETE SET NULL,
  joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_seen_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  is_active BOOLEAN NOT NULL DEFAULT true,
  CONSTRAINT chat_member_identity CHECK (user_id IS NOT NULL OR guest_name IS NOT NULL)
);

-- Create indexes
CREATE INDEX idx_chat_members_project_id ON project_chat_members(project_id);
CREATE INDEX idx_chat_members_user_id ON project_chat_members(user_id);

-- Enable RLS
ALTER TABLE project_chat_members ENABLE ROW LEVEL SECURITY;

-- RLS Policies for chat members
-- Allow project members to view chat members
CREATE POLICY "Project members can view chat members"
  ON project_chat_members FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM projects
      WHERE id = project_chat_members.project_id
      AND (creator_id = auth.uid() OR created_by = auth.uid() OR editor_id = auth.uid() OR client_id = auth.uid())
    )
    OR user_id = auth.uid()
  );

-- Allow users to join chat
CREATE POLICY "Users can join project chat"
  ON project_chat_members FOR INSERT
  WITH CHECK (
    user_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM project_shares
      WHERE project_id = project_chat_members.project_id
      AND is_active = true
      AND access_level IN ('chat', 'edit', 'admin', 'owner')
    )
  );

-- Allow users to update their own chat membership
CREATE POLICY "Users can update their own membership"
  ON project_chat_members FOR UPDATE
  USING (user_id = auth.uid());

-- =====================================================
-- 4. HELPER FUNCTIONS
-- =====================================================

-- Function to check if user has share access
CREATE OR REPLACE FUNCTION has_share_access(
  p_project_id UUID,
  p_user_id UUID,
  p_required_level TEXT
)
RETURNS BOOLEAN AS $$
DECLARE
  v_has_access BOOLEAN;
BEGIN
  -- Check if user has an active share with required access level
  SELECT EXISTS (
    SELECT 1 FROM project_shares
    WHERE project_id = p_project_id
    AND (shared_with_user_id = p_user_id OR shared_with_user_id IS NULL)
    AND is_active = true
    AND (expires_at IS NULL OR expires_at > now())
    AND CASE
      WHEN p_required_level = 'view' THEN access_level IN ('view', 'edit', 'chat', 'admin', 'owner')
      WHEN p_required_level = 'edit' THEN access_level IN ('edit', 'chat', 'admin', 'owner')
      WHEN p_required_level = 'chat' THEN access_level IN ('chat', 'admin', 'owner')
      WHEN p_required_level = 'admin' THEN access_level IN ('admin', 'owner')
      WHEN p_required_level = 'owner' THEN access_level = 'owner'
      ELSE false
    END
  ) INTO v_has_access;
  
  RETURN v_has_access;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 5. UPDATE TRIGGERS
-- =====================================================

-- Trigger to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_project_shares_updated_at
  BEFORE UPDATE ON project_shares
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- 6. GRANT PERMISSIONS
-- =====================================================

-- Grant permissions for authenticated users
GRANT SELECT, INSERT ON project_shares TO authenticated;
GRANT SELECT, INSERT ON project_share_access_logs TO authenticated;
GRANT SELECT, INSERT, UPDATE ON project_chat_members TO authenticated;

-- Grant select permission for anonymous users (for public share links)
GRANT SELECT ON project_shares TO anon;
GRANT INSERT ON project_share_access_logs TO anon;

-- =====================================================
-- VERIFICATION QUERIES
-- =====================================================

-- Uncomment to verify tables were created
-- SELECT table_name FROM information_schema.tables 
-- WHERE table_schema = 'public' 
-- AND table_name IN ('project_shares', 'project_share_access_logs', 'project_chat_members');

-- Uncomment to verify RLS is enabled
-- SELECT tablename, rowsecurity FROM pg_tables 
-- WHERE schemaname = 'public' 
-- AND tablename IN ('project_shares', 'project_share_access_logs', 'project_chat_members');

-- =====================================================
-- NOTES:
-- =====================================================
-- 1. Make sure 'projects' table exists with columns: id, creator_id, created_by, editor_id, client_id
-- 2. Run this script in Supabase SQL Editor
-- 3. After running, verify tables in Table Editor
-- 4. Test share creation from your app
-- =====================================================
