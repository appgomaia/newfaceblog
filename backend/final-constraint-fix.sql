-- Final fix for all remaining database constraints
-- Execute this in Supabase SQL Editor

-- 1. Make author_id nullable in articles table
ALTER TABLE articles ALTER COLUMN author_id DROP NOT NULL;

-- 2. Verify the articles table structure
SELECT column_name, is_nullable, data_type, column_default
FROM information_schema.columns 
WHERE table_name = 'articles' 
ORDER BY ordinal_position;

-- 3. Check if there are any other NOT NULL constraints causing issues
SELECT 
    table_name,
    column_name,
    is_nullable,
    data_type
FROM information_schema.columns 
WHERE table_name IN ('articles', 'users', 'categories', 'tags')
  AND is_nullable = 'NO'
  AND column_default IS NULL
ORDER BY table_name, column_name;

-- 4. Add helpful comments
COMMENT ON COLUMN articles.author_id IS 'Author ID - nullable for development, will be required when user authentication is implemented';

-- 5. Verify RLS is still disabled (should show 'f' for false)
SELECT schemaname, tablename, rowsecurity 
FROM pg_tables 
WHERE tablename IN ('articles', 'users', 'categories', 'tags');
