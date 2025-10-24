-- =====================================================
-- COMPLETE MISSING COLUMNS FIX - Run this in Supabase SQL Editor
-- =====================================================
-- This fixes ALL missing columns in projects, editors, and clients tables

-- STEP 1: Add ALL missing columns to PROJECTS table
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

  -- Add client_fee column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'client_fee'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN client_fee DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added client_fee column to projects';
  END IF;

  -- Add editor_fee column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'editor_fee'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN editor_fee DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added editor_fee column to projects';
  END IF;

  -- Add fee column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'fee'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN fee DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added fee column to projects';
  END IF;

  -- Add created_by column if missing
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

  -- Add other common project columns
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

  -- Add project_type column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'project_type'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN project_type TEXT DEFAULT 'youtube';
    RAISE NOTICE 'Added project_type column to projects';
  END IF;

  -- Add status column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'status'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN status TEXT DEFAULT 'draft';
    RAISE NOTICE 'Added status column to projects';
  END IF;

  -- Add raw_footage_link column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'raw_footage_link'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN raw_footage_link TEXT;
    RAISE NOTICE 'Added raw_footage_link column to projects';
  END IF;

  -- Add assigned_date column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'assigned_date'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN assigned_date TIMESTAMPTZ;
    RAISE NOTICE 'Added assigned_date column to projects';
  END IF;

  -- Add deadline column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'deadline'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN deadline TIMESTAMPTZ;
    RAISE NOTICE 'Added deadline column to projects';
  END IF;

  -- Add parent_project_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'parent_project_id'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN parent_project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE;
    RAISE NOTICE 'Added parent_project_id column to projects';
  END IF;

  -- Add is_subproject column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'is_subproject'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN is_subproject BOOLEAN DEFAULT FALSE;
    RAISE NOTICE 'Added is_subproject column to projects';
  END IF;

  -- Add hide_editor_from_client column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'hide_editor_from_client'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN hide_editor_from_client BOOLEAN DEFAULT FALSE;
    RAISE NOTICE 'Added hide_editor_from_client column to projects';
  END IF;

  -- Add description column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'description'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN description TEXT;
    RAISE NOTICE 'Added description column to projects';
  END IF;

  -- Add name column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'projects' 
    AND column_name = 'name'
  ) THEN
    ALTER TABLE public.projects ADD COLUMN name TEXT;
    RAISE NOTICE 'Added name column to projects';
  END IF;
END $$;

-- STEP 2: Add ALL missing columns to EDITORS table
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

  -- Add specialty column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'specialty'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN specialty TEXT;
    RAISE NOTICE 'Added specialty column to editors';
  END IF;

  -- Add hourly_rate column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'hourly_rate'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN hourly_rate DECIMAL(10, 2) DEFAULT 0;
    RAISE NOTICE 'Added hourly_rate column to editors';
  END IF;

  -- Add skills column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'skills'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN skills TEXT[];
    RAISE NOTICE 'Added skills column to editors';
  END IF;

  -- Add experience_years column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'experience_years'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN experience_years INTEGER DEFAULT 0;
    RAISE NOTICE 'Added experience_years column to editors';
  END IF;

  -- Add availability_status column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'availability_status'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN availability_status TEXT DEFAULT 'available';
    RAISE NOTICE 'Added availability_status column to editors';
  END IF;

  -- Add user_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'user_id'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL;
    CREATE INDEX IF NOT EXISTS idx_editors_user_id ON public.editors(user_id);
    RAISE NOTICE 'Added user_id column to editors';
  END IF;

  -- Add name column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'name'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN name TEXT;
    RAISE NOTICE 'Added name column to editors';
  END IF;

  -- Add email column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'email'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN email TEXT;
    RAISE NOTICE 'Added email column to editors';
  END IF;

  -- Add phone column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'editors' 
    AND column_name = 'phone'
  ) THEN
    ALTER TABLE public.editors ADD COLUMN phone TEXT;
    RAISE NOTICE 'Added phone column to editors';
  END IF;
END $$;

-- STEP 3: Add ALL missing columns to CLIENTS table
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

  -- Add company_name column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'company_name'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN company_name TEXT;
    RAISE NOTICE 'Added company_name column to clients';
  END IF;

  -- Add industry column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'industry'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN industry TEXT;
    RAISE NOTICE 'Added industry column to clients';
  END IF;

  -- Add budget_range column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'budget_range'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN budget_range TEXT;
    RAISE NOTICE 'Added budget_range column to clients';
  END IF;

  -- Add preferred_communication column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'preferred_communication'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN preferred_communication TEXT DEFAULT 'email';
    RAISE NOTICE 'Added preferred_communication column to clients';
  END IF;

  -- Add user_id column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'user_id'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL;
    CREATE INDEX IF NOT EXISTS idx_clients_user_id ON public.clients(user_id);
    RAISE NOTICE 'Added user_id column to clients';
  END IF;

  -- Add name column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'name'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN name TEXT;
    RAISE NOTICE 'Added name column to clients';
  END IF;

  -- Add email column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'email'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN email TEXT;
    RAISE NOTICE 'Added email column to clients';
  END IF;

  -- Add phone column if missing
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' 
    AND table_name = 'clients' 
    AND column_name = 'phone'
  ) THEN
    ALTER TABLE public.clients ADD COLUMN phone TEXT;
    RAISE NOTICE 'Added phone column to clients';
  END IF;
END $$;

-- STEP 4: Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_projects_agency_margin ON public.projects(agency_margin);
CREATE INDEX IF NOT EXISTS idx_projects_client_fee ON public.projects(client_fee);
CREATE INDEX IF NOT EXISTS idx_projects_editor_fee ON public.projects(editor_fee);
CREATE INDEX IF NOT EXISTS idx_projects_fee ON public.projects(fee);
CREATE INDEX IF NOT EXISTS idx_projects_status ON public.projects(status);
CREATE INDEX IF NOT EXISTS idx_projects_project_type ON public.projects(project_type);

CREATE INDEX IF NOT EXISTS idx_editors_monthly_salary ON public.editors(monthly_salary);
CREATE INDEX IF NOT EXISTS idx_editors_hourly_rate ON public.editors(hourly_rate);
CREATE INDEX IF NOT EXISTS idx_editors_specialty ON public.editors(specialty);
CREATE INDEX IF NOT EXISTS idx_editors_availability_status ON public.editors(availability_status);

CREATE INDEX IF NOT EXISTS idx_clients_employment_type ON public.clients(employment_type);
CREATE INDEX IF NOT EXISTS idx_clients_company_name ON public.clients(company_name);
CREATE INDEX IF NOT EXISTS idx_clients_industry ON public.clients(industry);

-- STEP 5: Test the fix
SELECT 'Complete missing columns fix completed successfully!' as status;

-- Test queries to verify all columns exist
SELECT 
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'projects' AND column_name = 'agency_margin'
  ) THEN 'agency_margin exists' ELSE 'agency_margin missing' END as projects_agency_margin,
  
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'projects' AND column_name = 'client_fee'
  ) THEN 'client_fee exists' ELSE 'client_fee missing' END as projects_client_fee,
  
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'projects' AND column_name = 'hide_editor_from_client'
  ) THEN 'hide_editor_from_client exists' ELSE 'hide_editor_from_client missing' END as projects_hide_editor,
  
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'editors' AND column_name = 'monthly_salary'
  ) THEN 'monthly_salary exists' ELSE 'monthly_salary missing' END as editors_monthly_salary,
  
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'editors' AND column_name = 'specialty'
  ) THEN 'specialty exists' ELSE 'specialty missing' END as editors_specialty,
  
  CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public' AND table_name = 'clients' AND column_name = 'employment_type'
  ) THEN 'employment_type exists' ELSE 'employment_type missing' END as clients_employment_type;
