# RLS Policy Fix for Project Creation Issue

## समस्या (Problem)
जब आप नया project create करने की कोशिश करते हैं, तो यह error आता है:
```
new row violates row-level security policy for table "conversations"
```

## कारण (Root Cause)
1. **Projects Table**: जब नया project create होता है, तो automatically उसके लिए एक conversation भी create होता है (यह application logic में होता है जब user पहली बार project chat open करता है)
2. **Missing RLS Policies**: `conversations` table की RLS (Row Level Security) policies properly configured नहीं थीं
3. **Permission Denied**: जब project create होता है और conversation auto-create होने की कोशिश करता है, तो RLS policy user को permission नहीं देती

## समाधान (Solution)

### Step 1: Supabase Dashboard खोलें
1. [Supabase Dashboard](https://supabase.com/dashboard) पर जाएं
2. अपना project select करें
3. Left sidebar में **SQL Editor** पर click करें

### Step 2: SQL Script Run करें
1. **New Query** button click करें
2. `scripts/fix-all-rls-policies.sql` file का पूरा content copy करें
3. SQL Editor में paste करें
4. **Run** button click करें

### Step 3: Verify करें
Script के end में verification queries हैं जो show करेंगी कि policies सही तरीके से create हुई हैं या नहीं।

आपको ऐसा output दिखना चाहिए:
```
Projects table policies:
- Users can view projects they are part of (SELECT)
- Users can create projects (INSERT)
- Users can update projects they are part of (UPDATE)
- Users can delete their own projects (DELETE)

Conversations table policies:
- Users can view conversations they are part of (SELECT)
- Users can create conversations for their projects (INSERT)
- Users can update their conversations (UPDATE)
- Users can delete their conversations (DELETE)
```

### Step 4: Test करें
1. Application में वापस जाएं
2. नया project create करने की कोशिश करें
3. अब error नहीं आना चाहिए और project successfully create हो जाना चाहिए

## Technical Details

### Projects Table RLS
- **SELECT**: User उन projects को देख सकता है जहाँ वह creator, editor, client, या shared member है
- **INSERT**: User सिर्फ अपने नाम से project create कर सकता है (creator_id = auth.uid())
- **UPDATE**: Creator, editor, या client project update कर सकते हैं
- **DELETE**: सिर्फ creator project delete कर सकता है

### Conversations Table RLS
- **SELECT**: User उन conversations को देख सकता है जिनके projects में उसकी access है
- **INSERT**: User उन projects के लिए conversation create कर सकता है जहाँ वह member है
- **UPDATE**: Project members conversation update कर सकते हैं
- **DELETE**: सिर्फ project creator conversation delete कर सकता है

## Security Notes
✅ यह RLS policies सुरक्षित हैं और proper access control maintain करती हैं
✅ Users सिर्फ उन्हीं resources को access कर सकते हैं जिनकी उन्हें permission है
✅ कोई user दूसरे user के projects या conversations को unauthorized access नहीं कर सकता

## Troubleshooting
अगर फिर भी issue आता है:
1. Browser cache clear करें
2. Logout और login करें
3. Check करें कि user properly authenticated है
4. Supabase logs check करें: Dashboard > Logs > Postgres Logs

## Support
किसी भी doubt के लिए:
- Supabase Documentation: https://supabase.com/docs/guides/auth/row-level-security
- Project Issues: GitHub repository में issue create करें