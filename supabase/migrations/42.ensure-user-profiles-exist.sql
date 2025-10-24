-- =====================================================
-- ENSURE ALL USERS HAVE THEIR PROFILE RECORDS
-- =====================================================
-- This migration ensures that all existing users have their
-- corresponding editor/client profiles based on their user_category
-- =====================================================

-- =====================================================
-- FUNCTION: Ensure User Profiles Exist
-- =====================================================

CREATE OR REPLACE FUNCTION public.ensure_user_profiles()
RETURNS TABLE(
  user_id UUID,
  email TEXT,
  user_category TEXT,
  editor_created BOOLEAN,
  client_created BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  _user RECORD;
  _editor_created BOOLEAN;
  _client_created BOOLEAN;
BEGIN
  FOR _user IN 
    SELECT u.id, u.email, p.user_category, p.full_name
    FROM auth.users u
    JOIN public.profiles p ON p.id = u.id
  LOOP
    _editor_created := FALSE;
    _client_created := FALSE;
    
    -- Create editor profile if user_category is 'editor' and doesn't exist
    IF _user.user_category = 'editor' THEN
      -- Check if editor profile exists
      IF NOT EXISTS (
        SELECT 1 FROM public.editors e WHERE e.user_id = _user.id
      ) THEN
        -- Try to update existing record with matching email
        UPDATE public.editors
        SET user_id = _user.id,
            name = COALESCE(_user.full_name, editors.name),
            created_by = COALESCE(editors.created_by, _user.id)
        WHERE editors.email = _user.email
        AND editors.user_id IS NULL;
        
        -- If no record was updated, insert new one
        IF NOT FOUND THEN
          BEGIN
            INSERT INTO public.editors (user_id, name, email, employment_type, is_active, created_by)
            VALUES (
              _user.id,
              COALESCE(_user.full_name, split_part(_user.email, '@', 1)),
              _user.email,
              'freelance',
              true,
              _user.id
            );
            _editor_created := TRUE;
          EXCEPTION WHEN unique_violation THEN
            NULL; -- Ignore if already exists
          END;
        ELSE
          _editor_created := TRUE;
        END IF;
      END IF;
    END IF;
    
    -- Create client profile if user_category is 'client' or 'agency' and doesn't exist
    IF _user.user_category IN ('client', 'agency') THEN
      -- Check if client profile exists
      IF NOT EXISTS (
        SELECT 1 FROM public.clients c WHERE c.user_id = _user.id
      ) THEN
        -- Try to update existing record with matching email
        UPDATE public.clients
        SET user_id = _user.id,
            name = COALESCE(_user.full_name, clients.name),
            created_by = COALESCE(clients.created_by, _user.id),
            employment_type = CASE WHEN _user.user_category = 'agency' THEN 'company' ELSE clients.employment_type END
        WHERE clients.email = _user.email
        AND clients.user_id IS NULL;
        
        -- If no record was updated, insert new one
        IF NOT FOUND THEN
          BEGIN
            INSERT INTO public.clients (user_id, name, email, employment_type, is_active, created_by)
            VALUES (
              _user.id,
              COALESCE(_user.full_name, split_part(_user.email, '@', 1)),
              _user.email,
              CASE WHEN _user.user_category = 'agency' THEN 'company' ELSE 'individual' END,
              true,
              _user.id
            );
            _client_created := TRUE;
          EXCEPTION WHEN unique_violation THEN
            NULL; -- Ignore if already exists
          END;
        ELSE
          _client_created := TRUE;
        END IF;
      END IF;
    END IF;
    
    -- Return results for this user
    user_id := _user.id;
    email := _user.email;
    user_category := _user.user_category;
    editor_created := _editor_created;
    client_created := _client_created;
    RETURN NEXT;
  END LOOP;
END;
$$;

-- =====================================================
-- RUN THE PROFILE CREATION
-- =====================================================

DO $$
DECLARE
  _result RECORD;
  _total_users INT := 0;
  _editors_created INT := 0;
  _clients_created INT := 0;
BEGIN
  RAISE NOTICE '🔄 Ensuring all users have their profiles...';
  
  FOR _result IN SELECT * FROM public.ensure_user_profiles()
  LOOP
    _total_users := _total_users + 1;
    
    IF _result.editor_created THEN
      _editors_created := _editors_created + 1;
      RAISE NOTICE '✅ Created editor profile for: % (%)', _result.email, _result.user_category;
    END IF;
    
    IF _result.client_created THEN
      _clients_created := _clients_created + 1;
      RAISE NOTICE '✅ Created client profile for: % (%)', _result.email, _result.user_category;
    END IF;
  END LOOP;
  
  RAISE NOTICE '';
  RAISE NOTICE '📊 Summary:';
  RAISE NOTICE '   Total users processed: %', _total_users;
  RAISE NOTICE '   Editor profiles created: %', _editors_created;
  RAISE NOTICE '   Client profiles created: %', _clients_created;
END $$;

-- =====================================================
-- VERIFICATION QUERIES
-- =====================================================

DO $$
DECLARE
  _users_without_profiles INT;
BEGIN
  -- Check for users without corresponding profiles
  SELECT COUNT(*) INTO _users_without_profiles
  FROM public.profiles p
  LEFT JOIN public.editors e ON e.user_id = p.id
  LEFT JOIN public.clients c ON c.user_id = p.id
  WHERE (p.user_category = 'editor' AND e.id IS NULL)
     OR (p.user_category IN ('client', 'agency') AND c.id IS NULL);
  
  IF _users_without_profiles > 0 THEN
    RAISE WARNING '⚠️ Warning: % users still without profiles', _users_without_profiles;
  ELSE
    RAISE NOTICE '✅ All users have their corresponding profiles!';
  END IF;
  
  -- Show summary of profiles
  RAISE NOTICE '';
  RAISE NOTICE '📋 Profile Summary:';
  RAISE NOTICE '   Editors with user_id: %', (SELECT COUNT(*) FROM public.editors WHERE user_id IS NOT NULL);
  RAISE NOTICE '   Editors without user_id (contacts): %', (SELECT COUNT(*) FROM public.editors WHERE user_id IS NULL);
  RAISE NOTICE '   Clients with user_id: %', (SELECT COUNT(*) FROM public.clients WHERE user_id IS NOT NULL);
  RAISE NOTICE '   Clients without user_id (contacts): %', (SELECT COUNT(*) FROM public.clients WHERE user_id IS NULL);
  RAISE NOTICE '   Active relationships: %', (SELECT COUNT(*) FROM public.user_relationships WHERE status = 'active');
END $$;

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

COMMENT ON FUNCTION public.ensure_user_profiles IS 'Ensures all users have their corresponding editor/client profiles based on user_category';

