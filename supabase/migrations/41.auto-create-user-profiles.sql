-- =====================================================
-- AUTO CREATE USER PROFILES IN EDITORS/CLIENTS TABLES
-- =====================================================
-- Problem: Users don't have their own profile records in
-- editors/clients tables, so reciprocal relationships don't work
--
-- Solution: Automatically create editor/client profiles for users
-- based on their user_category
-- =====================================================

-- =====================================================
-- CREATE FUNCTION TO AUTO-CREATE USER PROFILES
-- =====================================================

CREATE OR REPLACE FUNCTION public.create_user_profile()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  _user_category TEXT;
  _full_name TEXT;
  _email TEXT;
BEGIN
  -- Get user details
  SELECT user_category, full_name, email
  INTO _user_category, _full_name, _email
  FROM public.profiles
  WHERE id = NEW.id;

  -- Create editor profile if user_category is 'editor'
  IF _user_category = 'editor' THEN
    INSERT INTO public.editors (
      user_id,
      name,
      email,
      employment_type,
      is_active,
      created_by
    ) VALUES (
      NEW.id,
      COALESCE(_full_name, split_part(NEW.email, '@', 1)),
      NEW.email,
      'freelance',
      true,
      NEW.id
    )
    ON CONFLICT (user_id) DO NOTHING;
  END IF;

  -- Create client profile if user_category is 'client' or 'agency'
  IF _user_category IN ('client', 'agency') THEN
    INSERT INTO public.clients (
      user_id,
      name,
      email,
      employment_type,
      is_active,
      created_by
    ) VALUES (
      NEW.id,
      COALESCE(_full_name, split_part(NEW.email, '@', 1)),
      NEW.email,
      CASE WHEN _user_category = 'agency' THEN 'company' ELSE 'individual' END,
      true,
      NEW.id
    )
    ON CONFLICT (user_id) DO NOTHING;
  END IF;

  RETURN NEW;
END;
$$;

-- =====================================================
-- CREATE TRIGGER ON PROFILES TABLE
-- =====================================================

DROP TRIGGER IF EXISTS trigger_create_user_profile ON public.profiles;

CREATE TRIGGER trigger_create_user_profile
  AFTER INSERT OR UPDATE OF user_category ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.create_user_profile();

-- =====================================================
-- BACKFILL EXISTING USERS
-- =====================================================

-- For editors: If record with email exists, update it to set user_id
-- Otherwise create new record
DO $$
DECLARE
  _profile RECORD;
BEGIN
  FOR _profile IN 
    SELECT p.id, p.full_name, u.email
    FROM public.profiles p
    JOIN auth.users u ON u.id = p.id
    WHERE p.user_category = 'editor'
    AND NOT EXISTS (SELECT 1 FROM public.editors e WHERE e.user_id = p.id)
  LOOP
    -- Try to update existing record with matching email
    UPDATE public.editors
    SET user_id = _profile.id,
        name = COALESCE(_profile.full_name, name),
        created_by = COALESCE(created_by, _profile.id)
    WHERE email = _profile.email
    AND user_id IS NULL;
    
    -- If no record was updated, insert new one
    IF NOT FOUND THEN
      BEGIN
        INSERT INTO public.editors (user_id, name, email, employment_type, is_active, created_by)
        VALUES (
          _profile.id,
          COALESCE(_profile.full_name, split_part(_profile.email, '@', 1)),
          _profile.email,
          'freelance',
          true,
          _profile.id
        );
      EXCEPTION
        WHEN unique_violation THEN
          -- Ignore if record already exists
          NULL;
      END;
    END IF;
  END LOOP;
END $$;

-- For clients: If record with email exists, update it to set user_id
-- Otherwise create new record
DO $$
DECLARE
  _profile RECORD;
BEGIN
  FOR _profile IN 
    SELECT p.id, p.full_name, u.email, p.user_category
    FROM public.profiles p
    JOIN auth.users u ON u.id = p.id
    WHERE p.user_category IN ('client', 'agency')
    AND NOT EXISTS (SELECT 1 FROM public.clients c WHERE c.user_id = p.id)
  LOOP
    -- Try to update existing record with matching email
    UPDATE public.clients
    SET user_id = _profile.id,
        name = COALESCE(_profile.full_name, name),
        created_by = COALESCE(created_by, _profile.id),
        employment_type = CASE WHEN _profile.user_category = 'agency' THEN 'company' ELSE employment_type END
    WHERE email = _profile.email
    AND user_id IS NULL;
    
    -- If no record was updated, insert new one
    IF NOT FOUND THEN
      BEGIN
        INSERT INTO public.clients (user_id, name, email, employment_type, is_active, created_by)
        VALUES (
          _profile.id,
          COALESCE(_profile.full_name, split_part(_profile.email, '@', 1)),
          _profile.email,
          CASE WHEN _profile.user_category = 'agency' THEN 'company' ELSE 'individual' END,
          true,
          _profile.id
        );
      EXCEPTION
        WHEN unique_violation THEN
          -- Ignore if record already exists
          NULL;
      END;
    END IF;
  END LOOP;
END $$;

-- =====================================================
-- ADD UNIQUE CONSTRAINT ON USER_ID
-- =====================================================

-- Ensure each user can only have one editor profile
CREATE UNIQUE INDEX IF NOT EXISTS idx_editors_user_id_unique 
ON public.editors(user_id) 
WHERE user_id IS NOT NULL;

-- Ensure each user can only have one client profile
CREATE UNIQUE INDEX IF NOT EXISTS idx_clients_user_id_unique 
ON public.clients(user_id) 
WHERE user_id IS NOT NULL;

-- =====================================================
-- MIGRATION COMPLETE
-- =====================================================

DO $$
DECLARE
  _editors_created INT;
  _clients_created INT;
BEGIN
  SELECT COUNT(*) INTO _editors_created FROM public.editors WHERE user_id IS NOT NULL;
  SELECT COUNT(*) INTO _clients_created FROM public.clients WHERE user_id IS NOT NULL;
  
  RAISE NOTICE '✅ User profile auto-creation enabled!';
  RAISE NOTICE '👤 Created % editor profiles', _editors_created;
  RAISE NOTICE '👤 Created % client profiles', _clients_created;
  RAISE NOTICE '🔄 Future users will automatically get profiles based on user_category';
END $$;

