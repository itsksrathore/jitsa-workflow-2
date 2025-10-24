# Project Sharing 400 Error Fix Guide (Hindi)

## Problem
Jab project share karne ki koshish karte ho to ye error aata hai:
```
POST https://qxeunbblhoxzsmlykmwu.supabase.co/rest/v1/project_shares?select=* 400 (Bad Request)
```

## Root Cause
Supabase database me `project_shares` table ya to:
1. Exist nahi karti
2. Ya schema mismatch hai
3. Ya RLS policies properly configured nahi hain

## Solution Steps

### Step 1: Supabase SQL Editor Me Script Run Karein

1. **Supabase Dashboard** kholen: https://supabase.com/dashboard
2. Apna project select karein
3. Left sidebar me **SQL Editor** par click karein
4. **New Query** button par click karein
5. `scripts/setup-project-sharing-supabase.sql` file ka content copy karein
6. SQL Editor me paste karein
7. **Run** button (ya Ctrl+Enter) press karein

### Step 2: Verify Table Creation

Script run karne ke baad, verify karein:

1. Left sidebar me **Table Editor** par click karein
2. Ye 3 tables dikhni chahiye:
   - `project_shares`
   - `project_share_access_logs`
   - `project_chat_members`

### Step 3: Check RLS Policies

1. `project_shares` table par click karein
2. Top me **RLS** tab par click karein
3. Ye policies dikhni chahiye:
   - ✅ Users can view their own shares
   - ✅ Users can create shares for their projects
   - ✅ Users can update their own shares
   - ✅ Users can delete their own shares
   - ✅ Public can view active shares by token

### Step 4: Test Share Creation

1. App refresh karein (Ctrl+F5)
2. Projects page par jayein
3. Kisi bhi project ke Share button par click karein
4. Permissions select karein:
   - View: Always ON
   - Edit: ON/OFF (optional)
   - Chat: ON/OFF (optional)
5. "Create Share Link" button par click karein

Agar sab kuch sahi hai to:
- ✅ Link successfully generate hogi
- ✅ Green toast notification dikhai dega
- ✅ Link "Active Links" tab me dikhai degi

## Troubleshooting

### Error: "relation 'projects' does not exist"

**Solution**: `projects` table ensure karein ki exist karti hai. Agar nahi to pehle projects table create karein.

### Error: "foreign key violation"

**Solution**: Check karein ki `projects` table me ye columns hain:
- `id` (UUID)
- `creator_id` (UUID)
- `created_by` (UUID)
- `editor_id` (UUID)
- `client_id` (UUID)

### Error: "new row violates row-level security policy"

**Solution**: 
1. Check karein ki user properly logged in hai
2. RLS policies properly configured hain (Step 3 dekhen)
3. User ke paas project create karne ka permission hai

### Error: "permission denied for table project_shares"

**Solution**: Script me GRANT statements properly run hui hain ya nahi check karein:
```sql
GRANT SELECT, INSERT ON project_shares TO authenticated;
```

## Schema Details

### project_shares Table

| Column | Type | Description |
|--------|------|-------------|
| id | UUID | Primary key (auto-generated) |
| project_id | UUID | Foreign key to projects table |
| shared_by | UUID | User who created the share |
| shared_with_user_id | UUID | (Optional) Specific user |
| share_token | TEXT | Unique token for share link |
| access_level | TEXT | 'view', 'edit', 'chat', 'admin', 'owner' |
| is_active | BOOLEAN | Link active/inactive status |
| expires_at | TIMESTAMPTZ | (Optional) Expiration time |
| created_at | TIMESTAMPTZ | Creation timestamp |
| updated_at | TIMESTAMPTZ | Last update timestamp |

### Access Levels Explained

| Level | Can View | Can Edit/Feedback | Can Chat | Can Manage |
|-------|----------|-------------------|----------|------------|
| view | ✅ | ❌ | ❌ | ❌ |
| edit | ✅ | ✅ | ❌ | ❌ |
| chat | ✅ | ✅ | ✅ | ❌ |
| admin | ✅ | ✅ | ✅ | ✅ |
| owner | ✅ | ✅ | ✅ | ✅ |

## Code Changes Made

### Updated: `src/lib/supabase-client.ts`

`createProjectShare` function me improvements:
- ✅ Better error handling
- ✅ Proper payload structure matching Supabase schema
- ✅ Console logs for debugging
- ✅ Validation for required fields

## Testing Checklist

After running the SQL script:

- [ ] Tables created successfully in Supabase
- [ ] RLS policies visible in Table Editor
- [ ] Can create share link without 400 error
- [ ] Link appears in "Active Links" tab
- [ ] Can copy link to clipboard
- [ ] Can open share link in new tab
- [ ] Share link shows correct permissions
- [ ] Can deactivate/activate links
- [ ] Can delete links
- [ ] Access logs are recorded (if implemented)

## Common Issues & Solutions

### Issue 1: "Failed to fetch" Error

**Cause**: Network connectivity or Supabase URL misconfigured

**Solution**:
1. Check `.env` file has correct `VITE_SUPABASE_URL`
2. Check internet connection
3. Verify Supabase project is not paused

### Issue 2: Share Link Not Working

**Cause**: Link deactivated or expired

**Solution**:
1. Check "Active Links" tab
2. Verify `is_active` is true
3. Check `expires_at` is not in past

### Issue 3: Can't See Shared Projects

**Cause**: RLS policies blocking access

**Solution**:
1. Verify user is authenticated
2. Check share token is correct
3. Verify RLS policy "Public can view active shares by token" exists

## Important Notes

1. **Security**: Share links are publicly accessible via token. Don't share tokens in public places.

2. **Performance**: Indexes are created on commonly queried columns for better performance.

3. **Cleanup**: Old/expired shares should be periodically cleaned up to maintain database performance.

4. **Backup**: Before running SQL scripts in production, always take a database backup.

## Need Help?

Agar abhi bhi problem aa rahi hai to:

1. Browser console check karein (F12 → Console tab)
2. Supabase Logs check karein (Supabase Dashboard → Logs)
3. Error message screenshot lein
4. Project ID aur error details share karein

## Summary

Ye fix complete karne ke baad aapka project sharing feature fully functional ho jayega:

✅ Secure share links with unique tokens  
✅ Granular permission control (View, Edit, Chat)  
✅ Access logging and analytics  
✅ Guest user support  
✅ Proper RLS security  
✅ Clean, professional UI  

Happy Sharing! 🚀
