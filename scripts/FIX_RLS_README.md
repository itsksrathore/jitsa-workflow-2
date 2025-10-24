# RLS Infinite Recursion Fix - README

## समस्या (Problem)

आपकी app में projects को save, share, और delete करते समय ये errors आ रहे थे:

1. **Infinite Recursion Error**: `"infinite recursion detected in policy for relation 'projects'"`
2. **Schema Mismatch Error**: `"Could not find the 'subProjects' column"`

## समाधान (Solution)

### 1. RLS Policies Fix (Security Definer Functions)

**Problem**: RLS policies में tables एक दूसरे को reference कर रही थीं, जिससे infinite recursion हो रहा था।

**Solution**: Security definer functions का use करके RLS policies को fix किया गया।

### 2. Code Fix (subProjects Column)

**Problem**: Code database में एक column update करने की कोशिश कर रहा था जो exist नहीं करता।

**Solution**: Code को clean किया गया ताकि `subProjects` field database update में न जाए।

## कैसे Fix करें (How to Fix)

### Step 1: Supabase SQL Editor खोलें

1. अपने Supabase project में जाएं
2. Left sidebar में **SQL Editor** पर click करें
3. **New Query** button पर click करें

### Step 2: Script Run करें

1. `scripts/fix-rls-infinite-recursion.sql` file को खोलें
2. पूरा content copy करें
3. Supabase SQL Editor में paste करें
4. **Run** button पर click करें (या Ctrl/Cmd + Enter दबाएं)

### Step 3: Verify करें

Script के end में एक verification query है जो सभी policies दिखाएगी। Check करें कि:

- ✅ `projects` table के लिए 4 policies हैं (SELECT, INSERT, UPDATE, DELETE)
- ✅ `project_shares` table के लिए 4 policies हैं
- ✅ `conversations` table के लिए 4 policies हैं
- ✅ `messages` table के लिए 4 policies हैं
- ✅ `project_chat_members` table के लिए 4 policies हैं

## क्या बदला (What Changed)

### Database Level (Security Definer Functions)

3 नए security definer functions बनाए गए:

1. **`user_has_project_access(user_id, project_id)`**
   - Check करता है कि user को project access है या नहीं
   - Creator, editor, client, या shared user हो सकता है

2. **`user_is_project_creator(user_id, project_id)`**
   - Check करता है कि user project का creator है या नहीं

3. **`user_is_project_member(user_id, project_id)`**
   - Check करता है कि user project का member है (creator/editor/client)

### Code Level

1. **Projects.tsx**: `subProjects` field को properly handle किया
2. **Delete function**: `refetchProjects()` को properly call किया

## Testing करें

Script run करने के बाद ये test करें:

1. ✅ **Project Create**: Naya project बना सकते हैं
2. ✅ **Project Update**: Existing project update कर सकते हैं
3. ✅ **Project Delete**: Project delete कर सकते हैं
4. ✅ **Project Share**: Project share कर सकते हैं
5. ✅ **Sub-Projects**: Sub-projects बना सकते हैं

## अगर फिर भी Error आए (Troubleshooting)

### Error: "permission denied for function"

**Solution**: Functions को manually grant करें:

```sql
GRANT EXECUTE ON FUNCTION public.user_has_project_access TO authenticated;
GRANT EXECUTE ON FUNCTION public.user_is_project_creator TO authenticated;
GRANT EXECUTE ON FUNCTION public.user_is_project_member TO authenticated;
```

### Error: "column does not exist"

**Solution**: Table का schema check करें:

```sql
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'projects';
```

## Important Notes

⚠️ **Backup लें**: Script run करने से पहले अपने database का backup लें

✅ **Production में सावधानी**: यह script production database पर direct run करने से पहले staging environment में test करें

🔒 **Security**: ये changes security improve करते हैं और infinite recursion fix करते हैं

## Contact & Support

अगर कोई problem हो तो:

1. Console logs check करें
2. Supabase logs देखें: Dashboard → Database → Logs
3. Network tab में API errors check करें

---

**Last Updated**: 2025-10-20
**Script Version**: 1.0
**Compatibility**: Supabase PostgreSQL 15+
