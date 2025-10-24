-- Fix notifications table structure
-- Add missing priority column and fix column issues

-- Add priority column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'notifications' 
        AND column_name = 'priority'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.notifications 
        ADD COLUMN priority TEXT DEFAULT 'info';
    END IF;
END $$;

-- Add created_at column if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'notifications' 
        AND column_name = 'created_at'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.notifications 
        ADD COLUMN created_at TIMESTAMPTZ DEFAULT NOW();
    END IF;
END $$;

-- Rename is_read to read if needed
DO $$ 
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'notifications' 
        AND column_name = 'is_read'
        AND table_schema = 'public'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'notifications' 
        AND column_name = 'read'
        AND table_schema = 'public'
    ) THEN
        ALTER TABLE public.notifications 
        RENAME COLUMN is_read TO read;
    END IF;
END $$;

-- Update existing notifications to have proper priority
UPDATE public.notifications 
SET priority = CASE 
    WHEN type = 'project_created' THEN 'info'
    WHEN type = 'project_assigned' THEN 'info'
    WHEN type = 'version_added' THEN 'important'
    WHEN type = 'feedback_added' THEN 'important'
    WHEN type = 'correction_requested' THEN 'critical'
    WHEN type = 'project_approved' THEN 'info'
    WHEN type = 'project_rejected' THEN 'critical'
    WHEN type = 'invoice_generated' THEN 'info'
    WHEN type = 'payment_received' THEN 'info'
    WHEN type = 'payment_failed' THEN 'critical'
    WHEN type = 'chat_message' THEN 'info'
    WHEN type = 'deadline_approaching' THEN 'important'
    WHEN type = 'deadline_overdue' THEN 'critical'
    WHEN type = 'system_alert' THEN 'important'
    ELSE 'info'
END
WHERE priority IS NULL OR priority = '';

-- Create index for better performance
CREATE INDEX IF NOT EXISTS idx_notifications_user_priority 
ON public.notifications(user_id, priority);

CREATE INDEX IF NOT EXISTS idx_notifications_user_read 
ON public.notifications(user_id, read);

CREATE INDEX IF NOT EXISTS idx_notifications_created_at 
ON public.notifications(created_at DESC);

-- Update RLS policies to include priority column
DROP POLICY IF EXISTS "Users can view own notifications" ON public.notifications;
CREATE POLICY "Users can view own notifications" ON public.notifications
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own notifications" ON public.notifications;
CREATE POLICY "Users can update own notifications" ON public.notifications
  FOR UPDATE USING (auth.uid() = user_id);

-- Add policy for inserting notifications
DROP POLICY IF EXISTS "Users can insert own notifications" ON public.notifications;
CREATE POLICY "Users can insert own notifications" ON public.notifications
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Add policy for deleting notifications
DROP POLICY IF EXISTS "Users can delete own notifications" ON public.notifications;
CREATE POLICY "Users can delete own notifications" ON public.notifications
  FOR DELETE USING (auth.uid() = user_id);

-- Ensure realtime is enabled for notifications (only if not already added)
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' 
        AND tablename = 'notifications' 
        AND schemaname = 'public'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
    END IF;
END $$;
