-- =====================================================
-- MISSING COLUMNS FIX - Run this in Supabase SQL Editor
-- =====================================================
-- This fixes missing columns in projects, editors, and clients tables

-- STEP 1: Add missing columns to PROJECTS table
DO $$
BEGIN
  -- Add agency_margin column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'agency_margin'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN agency_margin DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added agency_margin column to projects';
  END IF;

  -- Add other common project columns that might be missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'created_by'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_projects_created_by ON public.projects(created_by);
    RAISE NOTICE 'Added created_by column to projects';
  END IF;

  -- Add pricing columns if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'base_price'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN base_price DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added base_price column to projects';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'total_cost'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN total_cost DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added total_cost column to projects';
  END IF;
END $$;

-- STEP 2: Add missing columns to EDITORS table
DO $$
BEGIN
  -- Add monthly_salary column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'monthly_salary'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN monthly_salary DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added monthly_salary column to editors';
  END IF;

  -- Add other common editor columns
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'hourly_rate'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN hourly_rate DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added hourly_rate column to editors';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'skills'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN skills TEXT[];
    RAISE NOTICE 'Added skills column to editors';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'experience_years'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN experience_years INTEGER DEFAULT 0;
    RAISE NOTICE 'Added experience_years column to editors';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'availability_status'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN availability_status TEXT DEFAULT 'available';
    RAISE NOTICE 'Added availability_status column to editors';
  END IF;
END $$;

-- STEP 3: Add missing columns to CLIENTS table
DO $$
BEGIN
  -- Add employment_type column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'employment_type'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN employment_type TEXT DEFAULT 'full_time';
    RAISE NOTICE 'Added employment_type column to clients';
  END IF;

  -- Add other common client columns
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'company_name'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN company_name TEXT;
    RAISE NOTICE 'Added company_name column to clients';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'industry'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN industry TEXT;
    RAISE NOTICE 'Added industry column to clients';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'budget_range'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN budget_range TEXT;
    RAISE NOTICE 'Added budget_range column to clients';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'preferred_communication'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN preferred_communication TEXT DEFAULT 'email';
    RAISE NOTICE 'Added preferred_communication column to clients';
  END IF;
END $$;

-- STEP 4: Add missing columns to PROJECT_SHARES table (if needed)
DO $$
BEGIN
  -- Add shared_with_user_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'project_shares' 
    AND column_name = 'shared_with_user_id'
  ) THEN
    ALTER TABLE public.project_shares ADD COLUMN shared_with_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE;
    CREATE INDEX IF NOT EXISTS idx_project_shares_shared_with_user_id ON public.project_shares(shared_with_user_id);
    RAISE NOTICE 'Added shared_with_user_id column to project_shares';
  END IF;
END $$;

-- STEP 5: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_projects_agency_margin ON public.projects(agency_margin);
CREATE INDEX IF NOT EXISTS idx_editors_monthly_salary ON public.editors(monthly_salary);
CREATE INDEX IF NOT EXISTS idx_editors_hourly_rate ON public.editors(hourly_rate);
CREATE INDEX IF NOT EXISTS idx_clients_employment_type ON public.clients(employment_type);
CREATE INDEX IF NOT EXISTS idx_clients_company_name ON public.clients(company_name);

-- STEP 6: Test the fix
SELECT 'Missing columns fix completed successfully!' as status;

-- Test queries to verify columns exist
SELECT 
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'projects' AND column_name = 'agency_margin'
  ) THEN 'agency_margin exists' ELSE 'agency_margin missing' END as projects_status,
  
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'editors' AND column_name = 'monthly_salary'
  ) THEN 'monthly_salary exists' ELSE 'monthly_salary missing' END as editors_status,
  
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'clients' AND column_name = 'employment_type'
  ) THEN 'employment_type exists' ELSE 'employment_type missing' END as clients_status;
