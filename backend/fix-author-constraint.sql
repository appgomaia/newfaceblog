-- Fix author_id constraint in articles table
-- This script will make author_id nullable temporarily for development

-- Make author_id nullable in articles table
ALTER TABLE articles ALTER COLUMN author_id DROP NOT NULL;

-- Verify the change
SELECT column_name, is_nullable, data_type 
FROM information_schema.columns 
WHERE table_name = 'articles' AND column_name = 'author_id';

-- Optional: Add a comment explaining this is temporary
COMMENT ON COLUMN articles.author_id IS 'Author ID - temporarily nullable for development, will be required when user auth is implemented';
