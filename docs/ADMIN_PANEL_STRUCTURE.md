# Admin Panel - Complete Structure

## ✅ Admin Panel Features

### 1. Dashboard (`/admin`)
- **Stats Overview**: Total Users, Projects, Revenue, Active Subscriptions
- **Quick Access**: Database Management, User Management, System Configuration
- **Beautiful UI**: Gradient cards, hover effects, organized sections

### 2. Database Management
- **Database Overview** (`/admin/database`) - Database health, connections, stats
- **Tables** (`/admin/tables`) - Browse and manage all database tables
- **Query Console** (`/admin/query`) - Execute SQL queries safely
- **Migrations** (`/admin/migrations`) - Manage database migrations
- **Backups** (`/admin/backups`) - Create and restore database backups
- **Performance** (`/admin/performance`) - Monitor database performance

### 3. User & Content Management
- **Users** (`/admin/users`) - Manage all users and roles
- **Projects** (`/admin/projects`) - Monitor all projects
- **Subscriptions** (`/admin/subscriptions`) - Manage user subscriptions
- **Payments** (`/admin/payments`) - Track payments and revenue

### 4. System Configuration
- **Notifications** (`/admin/notifications`) - Manage system notifications
- **AI Models** (`/admin/ai-models`) - Configure AI model settings
- **Settings** (`/admin/settings`) - System-wide settings
- **Plans Management** (`/admin/plans-management`) - Create and manage subscription plans

## 🔒 Security Features

### Admin Authentication
- **AdminAuthContext** - Centralized admin authentication
- **Role-Based Access** - Only admin users can access admin panel
- **Protected Routes** - All admin routes wrapped with authentication

### Admin Verification
```typescript
// Admin role check using user_roles table
const { data: role } = await supabase
  .from('user_roles')
  .select('role')
  .eq('user_id', user.id)
  .maybeSingle();

return role?.role === 'admin';
```

## 📁 File Structure

```
src/
├── pages/
│   ├── Admin.tsx                      # Main admin dashboard
│   ├── AdminTables.tsx                # Table explorer
│   ├── AdminQuery.tsx                 # Query console
│   ├── AdminUsers.tsx                 # User management
│   ├── AdminProjects.tsx              # Project management
│   ├── AdminPayments.tsx              # Payment tracking
│   ├── AdminSubscriptions.tsx         # Subscription management
│   ├── AdminSettings.tsx              # System settings
│   ├── AdminNotifications.tsx         # Notification management
│   ├── AdminPerformance.tsx           # Performance monitoring
│   ├── AdminMigrations.tsx            # Database migrations
│   ├── AdminBackups.tsx               # Backup management
│   ├── AdminAIModels.tsx              # AI configuration
│   └── admin/
│       └── DatabaseOverview.tsx       # Database overview
├── layouts/
│   └── AdminLayout.tsx                # Admin layout wrapper
├── components/
│   └── AdminSidebar.tsx              # Admin navigation sidebar
├── contexts/
│   └── AdminAuthContext.tsx          # Admin auth provider
└── services/
    └── admin/
        └── admin-supabase.service.ts # Admin Supabase operations
```

## 🎨 Design System

### Color Scheme
- **Primary**: Purple gradient (#8B5CF6 to #6366F1)
- **Success**: Green (#10B981)
- **Warning**: Orange (#F59E0B)
- **Error**: Red (#EF4444)

### UI Components
- **Cards**: Shadow effects, hover animations
- **Buttons**: Gradient backgrounds, icon support
- **Stats Cards**: Colored icons, formatted numbers
- **Sidebar**: Collapsible, icon-only mode

## 🔧 Database Functions

### Required Supabase Functions

#### 1. get_all_tables()
```sql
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
```

#### 2. get_table_schema(p_table_name text)
```sql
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
```

## 🚀 Setup Instructions

### 1. Create Admin User
```sql
-- Add admin role to user_roles table
INSERT INTO user_roles (user_id, role)
VALUES ('your-user-id', 'admin');
```

### 2. Install SQL Functions
Run the script: `scripts/create-admin-rpc-functions.sql` in Supabase SQL Editor

### 3. Access Admin Panel
Navigate to: `https://your-domain.com/admin`

## 📊 Features Summary

### ✅ Completed Features
- Dashboard with real-time stats
- User management (view, edit, delete)
- Project oversight (view all projects)
- Payment tracking (revenue, transactions)
- Subscription management (plans, users)
- Database table explorer
- Query console (safe SQL execution)
- Performance monitoring
- Backup management
- Notification system
- AI model configuration
- System settings

### 🎯 Admin Capabilities
- View all users and their details
- Manage user roles and permissions
- Monitor all projects
- Track financial metrics
- Configure subscription plans
- Send system-wide notifications
- Execute database queries
- Monitor system performance
- Create database backups
- Manage AI model settings

## 🔐 Security Best Practices

1. **Never store admin role in profiles table** - Use separate user_roles table
2. **Always use RLS policies** - Protect sensitive data
3. **Use security definer functions** - Prevent recursive RLS issues
4. **Validate all inputs** - Prevent SQL injection
5. **Log admin actions** - Maintain audit trail
6. **Use proper authentication** - Never rely on client-side checks

## 📝 Notes

- All admin routes are protected with authentication
- Admin sidebar is collapsible for better space utilization
- All database operations use Supabase RPC functions
- Stats are cached for better performance
- UI uses semantic design tokens from index.css
- All components follow consistent design patterns
