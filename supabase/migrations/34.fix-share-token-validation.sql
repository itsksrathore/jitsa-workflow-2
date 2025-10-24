-- Migration: Fix Share Token Validation
-- Description: Fix share token validation and improve error handling
-- Date: 2025-10-21

-- ==============================================
-- 1. IMPROVE SHARE TOKEN VALIDATION
-- ==============================================

-- Ensure project_shares table has proper RLS policies
-- Drop existing policies
DROP POLICY IF EXISTS "Public can view active shares" ON public.project_shares;
DROP POLICY IF EXISTS "Users can create shares for owned projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can delete shares for owned projects" ON public.project_shares;
DROP POLICY IF EXISTS "Users can update shares for owned projects" ON public.project_shares;

-- Create new policies
CREATE POLICY "Public can view active shares"
ON public.project_shares FOR SELECT
TO anon, authenticated
USING (is_active = true);

CREATE POLICY "Users can create shares for owned projects"
ON public.project_shares FOR INSERT
TO authenticated
WITH CHECK (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Users can delete shares for owned projects"
ON public.project_shares FOR DELETE
TO authenticated
USING (public.user_owns_project(auth.uid(), project_id));

CREATE POLICY "Users can update shares for owned projects"
ON public.project_shares FOR UPDATE
TO authenticated
USING (public.user_owns_project(auth.uid(), project_id))
WITH CHECK (public.user_owns_project(auth.uid(), project_id));

-- ==============================================
-- 2. ADD INDEXES FOR PERFORMANCE
-- ==============================================

-- Add index on share_token for faster lookups
CREATE INDEX IF NOT EXISTS idx_project_shares_token ON public.project_shares(share_token);
CREATE INDEX IF NOT EXISTS idx_project_shares_active ON public.project_shares(is_active);
CREATE INDEX IF NOT EXISTS idx_project_shares_project_id ON public.project_shares(project_id);

-- ==============================================
-- 3. IMPROVE PROJECT SHARES TABLE STRUCTURE
-- ==============================================

-- Add any missing columns
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS shared_with_email text;
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS shared_with_user_id uuid;
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS access_level text DEFAULT 'view';
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS is_active boolean DEFAULT true;
ALTER TABLE public.project_shares ADD COLUMN IF NOT EXISTS expires_at timestamp with time zone;

-- Add foreign key for shared_with_user_id
ALTER TABLE public.project_shares ADD CONSTRAINT IF NOT EXISTS project_shares_shared_with_user_id_fkey 
    FOREIGN KEY (shared_with_user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

-- ==============================================
-- 4. CREATE HELPER FUNCTIONS FOR SHARING
-- ==============================================

-- Function to validate share token
CREATE OR REPLACE FUNCTION public.validate_share_token(_token text)
RETURNS boolean AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM public.project_shares
    WHERE share_token = _token
      AND is_active = true
      AND (expires_at IS NULL OR expires_at > NOW())
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to get share info by token
CREATE OR REPLACE FUNCTION public.get_share_info(_token text)
RETURNS jsonb AS $$
DECLARE
  share_data jsonb;
BEGIN
  SELECT to_jsonb(ps.*) INTO share_data
  FROM public.project_shares ps
  WHERE ps.share_token = _token
    AND ps.is_active = true
    AND (ps.expires_at IS NULL OR ps.expires_at > NOW());
  
  RETURN share_data;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ==============================================
-- 5. CREATE TRIGGERS FOR SHARE ACCESS LOGGING
-- ==============================================

-- Create table for share access logs if it doesn't exist
CREATE TABLE IF NOT EXISTS public.project_share_access_logs (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  share_id uuid REFERENCES public.project_shares(id) ON DELETE CASCADE,
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  guest_identifier text,
  ip_address inet,
  user_agent text,
  accessed_at timestamp with time zone DEFAULT NOW()
);

-- Enable RLS on access logs
ALTER TABLE public.project_share_access_logs ENABLE ROW LEVEL SECURITY;

-- Create RLS policy for access logs
CREATE POLICY "Users can view their own access logs"
ON public.project_share_access_logs FOR SELECT
TO authenticated
USING (user_id = auth.uid());

CREATE POLICY "Anyone can insert access logs"
ON public.project_share_access_logs FOR INSERT
TO anon, authenticated
WITH CHECK (true);

-- ==============================================
-- 6. ADD COMMENTS FOR DOCUMENTATION
-- ==============================================

COMMENT ON TABLE public.project_shares IS 'Stores project sharing information with access tokens';
COMMENT ON COLUMN public.project_shares.share_token IS 'Unique token for accessing shared project';
COMMENT ON COLUMN public.project_shares.access_level IS 'Level of access: view, edit, chat, admin';
COMMENT ON COLUMN public.project_shares.is_active IS 'Whether the share link is currently active';
COMMENT ON COLUMN public.project_shares.expires_at IS 'Optional expiration date for the share link';

COMMENT ON TABLE public.project_share_access_logs IS 'Logs access to shared projects for analytics';
COMMENT ON COLUMN public.project_share_access_logs.guest_identifier IS 'Identifier for non-authenticated users';
COMMENT ON COLUMN public.project_share_access_logs.user_agent IS 'Browser user agent string';
COMMENT ON COLUMN public.project_share_access_logs.ip_address IS 'IP address of the user accessing the share';
