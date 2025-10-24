-- =====================================================
-- IMPROVE RELATIONSHIP CREATION TRIGGERS
-- =====================================================
-- This migration improves the auto-relationship creation triggers
-- to properly match users by email when user_id is NULL
-- =====================================================

-- =====================================================
-- IMPROVED EDITOR RELATIONSHIP TRIGGER
-- =====================================================

CREATE OR REPLACE FUNCTION public.auto_create_editor_relationship()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  _related_user_id UUID;
  _status TEXT;
BEGIN
  -- If created_by is NULL, can't create relationship
  IF NEW.created_by IS NULL THEN
    RETURN NEW;
  END IF;

  -- Try to find user by email if user_id is NULL
  IF NEW.user_id IS NULL AND NEW.email IS NOT NULL THEN
    SELECT id INTO _related_user_id
    FROM auth.users
    WHERE email = NEW.email
    LIMIT 1;
    
    -- If user found by email, set status to active, otherwise pending
    _status := CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END;
  ELSE
    _related_user_id := NEW.user_id;
    _status := 'active';
  END IF;

  -- Insert or update the relationship
  INSERT INTO public.user_relationships (
    initiator_user_id,
    related_user_id,
    related_email,
    relationship_type,
    editor_id,
    status
  ) VALUES (
    NEW.created_by,
    _related_user_id,
    NEW.email,
    'editor',
    NEW.id,
    _status
  )
  ON CONFLICT (initiator_user_id, related_user_id, relationship_type)
  WHERE related_user_id IS NOT NULL
  DO UPDATE SET 
    editor_id = NEW.id,
    status = 'active',
    accepted_at = CASE WHEN user_relationships.status = 'pending' THEN NOW() ELSE user_relationships.accepted_at END;

  -- Handle case where related_user_id is NULL (pending invitation)
  IF _related_user_id IS NULL THEN
    INSERT INTO public.user_relationships (
      initiator_user_id,
      related_user_id,
      related_email,
      relationship_type,
      editor_id,
      status
    ) VALUES (
      NEW.created_by,
      NULL,
      NEW.email,
      'editor',
      NEW.id,
      'pending'
    )
    ON CONFLICT (initiator_user_id, related_email, relationship_type)
    WHERE related_email IS NOT NULL AND related_user_id IS NULL
    DO UPDATE SET
      editor_id = NEW.id;
  END IF;

  -- Send notification if user account exists
  IF _related_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      user_id,
      title,
      message,
      type,
      priority
    )
    SELECT 
      _related_user_id,
      'Added as Editor',
      u.email || ' added you as their editor',
      'role_assigned',
      'high'
    FROM auth.users u
    WHERE u.id = NEW.created_by;
  END IF;

  RETURN NEW;
END;
$$;

-- =====================================================
-- IMPROVED CLIENT RELATIONSHIP TRIGGER
-- =====================================================

CREATE OR REPLACE FUNCTION public.auto_create_client_relationship()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  _related_user_id UUID;
  _status TEXT;
BEGIN
  -- If created_by is NULL, can't create relationship
  IF NEW.created_by IS NULL THEN
    RETURN NEW;
  END IF;

  -- Try to find user by email if user_id is NULL
  IF NEW.user_id IS NULL AND NEW.email IS NOT NULL THEN
    SELECT id INTO _related_user_id
    FROM auth.users
    WHERE email = NEW.email
    LIMIT 1;
    
    -- If user found by email, set status to active, otherwise pending
    _status := CASE WHEN _related_user_id IS NOT NULL THEN 'active' ELSE 'pending' END;
  ELSE
    _related_user_id := NEW.user_id;
    _status := 'active';
  END IF;

  -- Insert or update the relationship
  INSERT INTO public.user_relationships (
    initiator_user_id,
    related_user_id,
    related_email,
    relationship_type,
    client_id,
    status
  ) VALUES (
    NEW.created_by,
    _related_user_id,
    NEW.email,
    'client',
    NEW.id,
    _status
  )
  ON CONFLICT (initiator_user_id, related_user_id, relationship_type)
  WHERE related_user_id IS NOT NULL
  DO UPDATE SET 
    client_id = NEW.id,
    status = 'active',
    accepted_at = CASE WHEN user_relationships.status = 'pending' THEN NOW() ELSE user_relationships.accepted_at END;

  -- Handle case where related_user_id is NULL (pending invitation)
  IF _related_user_id IS NULL THEN
    INSERT INTO public.user_relationships (
      initiator_user_id,
      related_user_id,
      related_email,
      relationship_type,
      client_id,
      status
    ) VALUES (
      NEW.created_by,
      NULL,
      NEW.email,
      'client',
      NEW.id,
      'pending'
    )
    ON CONFLICT (initiator_user_id, related_email, relationship_type)
    WHERE related_email IS NOT NULL AND related_user_id IS NULL
    DO UPDATE SET
      client_id = NEW.id;
  END IF;

  -- Send notification if user account exists
  IF _related_user_id IS NOT NULL THEN
    INSERT INTO public.notifications (
      user_id,
      title,
      message,
      type,
      priority
    )
    SELECT 
      _related_user_id,
      'Added as Client',
      u.email || ' added you as their client',
      'role_assigned',
      'high'
    FROM auth.users u
    WHERE u.id = NEW.created_by;
  END IF;

  RETURN NEW;
END;
$$;

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

DO $$
BEGIN
  RAISE NOTICE '✅ Relationship triggers improved!';
  RAISE NOTICE '📧 Now properly matches users by email when user_id is NULL';
  RAISE NOTICE '🔔 Sends notifications when relationships are created';
END $$;

