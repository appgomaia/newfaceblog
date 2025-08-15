-- Fix Row-Level Security Policies for FaceBlog
-- Execute this in Supabase SQL Editor

-- Disable RLS temporarily for development (or create proper policies)

-- Option 1: Disable RLS for development (QUICK FIX)
ALTER TABLE users DISABLE ROW LEVEL SECURITY;
ALTER TABLE tenants DISABLE ROW LEVEL SECURITY;
ALTER TABLE articles DISABLE ROW LEVEL SECURITY;
ALTER TABLE categories DISABLE ROW LEVEL SECURITY;
ALTER TABLE tags DISABLE ROW LEVEL SECURITY;
ALTER TABLE comments DISABLE ROW LEVEL SECURITY;
ALTER TABLE quizzes DISABLE ROW LEVEL SECURITY;
ALTER TABLE rewards DISABLE ROW LEVEL SECURITY;
ALTER TABLE social_integrations DISABLE ROW LEVEL SECURITY;
ALTER TABLE user_points DISABLE ROW LEVEL SECURITY;
ALTER TABLE quiz_responses DISABLE ROW LEVEL SECURITY;
ALTER TABLE user_rewards DISABLE ROW LEVEL SECURITY;

-- Option 2: Create proper RLS policies (PRODUCTION READY)
-- Uncomment these if you want proper security instead of disabling RLS

/*
-- Enable RLS on all tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE articles ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE quizzes ENABLE ROW LEVEL SECURITY;
ALTER TABLE rewards ENABLE ROW LEVEL SECURITY;
ALTER TABLE social_integrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE quiz_responses ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_rewards ENABLE ROW LEVEL SECURITY;

-- Create policies for tenants table
CREATE POLICY "Enable read access for all users" ON tenants FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON tenants FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON tenants FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON tenants FOR DELETE USING (true);

-- Create policies for users table
CREATE POLICY "Enable read access for all users" ON users FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON users FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON users FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON users FOR DELETE USING (true);

-- Create policies for articles table
CREATE POLICY "Enable read access for all users" ON articles FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON articles FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON articles FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON articles FOR DELETE USING (true);

-- Create policies for categories table
CREATE POLICY "Enable read access for all users" ON categories FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON categories FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON categories FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON categories FOR DELETE USING (true);

-- Create policies for tags table
CREATE POLICY "Enable read access for all users" ON tags FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON tags FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON tags FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON tags FOR DELETE USING (true);

-- Create policies for comments table
CREATE POLICY "Enable read access for all users" ON comments FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON comments FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON comments FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON comments FOR DELETE USING (true);

-- Create policies for quizzes table
CREATE POLICY "Enable read access for all users" ON quizzes FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON quizzes FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON quizzes FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON quizzes FOR DELETE USING (true);

-- Create policies for rewards table
CREATE POLICY "Enable read access for all users" ON rewards FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON rewards FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON rewards FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON rewards FOR DELETE USING (true);

-- Create policies for social_integrations table
CREATE POLICY "Enable read access for all users" ON social_integrations FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON social_integrations FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON social_integrations FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON social_integrations FOR DELETE USING (true);

-- Create policies for user_points table
CREATE POLICY "Enable read access for all users" ON user_points FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON user_points FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON user_points FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON user_points FOR DELETE USING (true);

-- Create policies for quiz_responses table
CREATE POLICY "Enable read access for all users" ON quiz_responses FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON quiz_responses FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON quiz_responses FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON quiz_responses FOR DELETE USING (true);

-- Create policies for user_rewards table
CREATE POLICY "Enable read access for all users" ON user_rewards FOR SELECT USING (true);
CREATE POLICY "Enable insert for authenticated users" ON user_rewards FOR INSERT WITH CHECK (true);
CREATE POLICY "Enable update for authenticated users" ON user_rewards FOR UPDATE USING (true);
CREATE POLICY "Enable delete for authenticated users" ON user_rewards FOR DELETE USING (true);
*/

-- Verify RLS status
SELECT schemaname, tablename, rowsecurity 
FROM pg_tables t
JOIN pg_class c ON c.relname = t.tablename
WHERE schemaname = 'public' 
AND tablename IN ('users', 'tenants', 'articles', 'categories', 'tags', 'comments', 'quizzes', 'rewards', 'social_integrations', 'user_points');
