-- Create RPC functions for admin table management
-- These functions allow admins to view database structure

-- Drop existing functions if they exist
DROP FUNCTION IF EXISTS get_table_schema(text);
DROP FUNCTION IF EXISTS get_all_tables();

-- Function to get all tables in the public schema
CREATE OR REPLACE FUNCTION get_all_tables()
RETURNS TABLE (
  table_name text,
  row_count bigint
) 
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    t.tablename::text,
    COALESCE(s.n_live_tup, 0)::bigint as row_count
  FROM pg_tables t
  LEFT JOIN pg_stat_user_tables s ON t.tablename = s.relname
  WHERE t.schemaname = 'public'
  ORDER BY t.tablename;
END;
$$;

-- Function to get table schema information
CREATE OR REPLACE FUNCTION get_table_schema(p_table_name text)
RETURNS TABLE (
  name text,
  type text,
  nullable text,
  pk integer,
  dflt_value text
) 
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    c.column_name::text as name,
    c.data_type::text as type,
    c.is_nullable::text as nullable,
    CASE 
      WHEN pk.column_name IS NOT NULL THEN 1 
      ELSE 0 
    END as pk,
    c.column_default::text as dflt_value
  FROM information_schema.columns c
  LEFT JOIN (
    SELECT kcu.column_name
    FROM information_schema.table_constraints tc
    JOIN information_schema.key_column_usage kcu 
      ON tc.constraint_name = kcu.constraint_name
      AND tc.table_schema = kcu.table_schema
    WHERE tc.constraint_type = 'PRIMARY KEY'
      AND tc.table_name = p_table_name
      AND tc.table_schema = 'public'
  ) pk ON c.column_name = pk.column_name
  WHERE c.table_name = p_table_name
    AND c.table_schema = 'public'
  ORDER BY c.ordinal_position;
END;
$$;

-- Grant execute permissions to authenticated users
GRANT EXECUTE ON FUNCTION get_all_tables() TO authenticated;
GRANT EXECUTE ON FUNCTION get_table_schema(text) TO authenticated;
