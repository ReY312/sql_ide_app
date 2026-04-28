-- Enable necessary extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create saved_reports table
CREATE TABLE IF NOT EXISTS saved_reports (
    id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    natural_query TEXT NOT NULL,
    sql_query TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable Row Level Security
ALTER TABLE saved_reports ENABLE ROW LEVEL SECURITY;

-- Create policy for anonymous access (for demo purposes)
CREATE POLICY "Allow anonymous access" ON saved_reports
    FOR ALL
    TO anon
    USING (true)
    WITH CHECK (true);

-- Create RPC function to execute SQL queries (SELECT only)
CREATE OR REPLACE FUNCTION execute_sql(query TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    result JSONB;
    forbidden_keywords TEXT[] := ARRAY['INSERT', 'UPDATE', 'DELETE', 'DROP', 'CREATE', 'ALTER', 'TRUNCATE', 'GRANT', 'REVOKE'];
    upper_query TEXT;
BEGIN
    -- Normalize query
    upper_query := UPPER(TRIM(query));

    -- Check for forbidden keywords
    FOR i IN 1 .. ARRAY_LENGTH(forbidden_keywords, 1) LOOP
        IF upper_query ~* ('\b' || forbidden_keywords[i] || '\b') THEN
            RAISE EXCEPTION 'Forbidden SQL operation: %', forbidden_keywords[i];
        END IF;
    END LOOP;

    -- Verify it starts with SELECT
    IF NOT (upper_query ~ '^\s*SELECT') THEN
        RAISE EXCEPTION 'Query must start with SELECT';
    END IF;

    -- Execute and return as JSONB
    EXECUTE format('SELECT jsonb_agg(t) FROM (%s) AS t', query) INTO result;

    RETURN result;
EXCEPTION
    WHEN OTHERS THEN
        RETURN jsonb_build_object('error', SQLERRM);
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION execute_sql(TEXT) TO anon;
GRANT EXECUTE ON FUNCTION execute_sql(TEXT) TO authenticated;

-- Create function to get all tables
CREATE OR REPLACE FUNCTION get_tables()
RETURNS TABLE(table_name TEXT, table_schema TEXT)
LANGUAGE SQL
SECURITY DEFINER
AS $$
    SELECT table_name::TEXT, table_schema::TEXT
    FROM information_schema.tables
    WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
    AND table_type = 'BASE TABLE'
    ORDER BY table_schema, table_name;
$$;

GRANT EXECUTE ON FUNCTION get_tables() TO anon;
GRANT EXECUTE ON FUNCTION get_tables() TO authenticated;

-- Create function to get table columns
CREATE OR REPLACE FUNCTION get_table_columns(
    table_name TEXT,
    schema_name TEXT DEFAULT 'public'
)
RETURNS TABLE(
    column_name TEXT,
    data_type TEXT,
    is_nullable TEXT,
    column_default TEXT
)
LANGUAGE SQL
SECURITY DEFINER
AS $$
    SELECT
        c.column_name::TEXT,
        c.data_type::TEXT,
        c.is_nullable::TEXT,
        c.column_default::TEXT
    FROM information_schema.columns c
    WHERE c.table_name = table_name
    AND c.table_schema = schema_name
    ORDER BY c.ordinal_position;
$$;

GRANT EXECUTE ON FUNCTION get_table_columns(TEXT, TEXT) TO anon;
GRANT EXECUTE ON FUNCTION get_table_columns(TEXT, TEXT) TO authenticated;

-- Create function to get sample data
CREATE OR REPLACE FUNCTION get_sample_data(
    table_name TEXT,
    limit_rows INTEGER DEFAULT 5
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    result JSONB;
BEGIN
    EXECUTE format(
        'SELECT jsonb_agg(t) FROM (SELECT * FROM %I LIMIT %s) AS t',
        table_name,
        limit_rows
    ) INTO result;

    RETURN result;
EXCEPTION
    WHEN OTHERS THEN
        RETURN jsonb_build_object('error', SQLERRM);
END;
$$;

GRANT EXECUTE ON FUNCTION get_sample_data(TEXT, INTEGER) TO anon;
GRANT EXECUTE ON FUNCTION get_sample_data(TEXT, INTEGER) TO authenticated;

-- Create function to get table statistics
CREATE OR REPLACE FUNCTION get_table_stats(
    table_name TEXT,
    schema_name TEXT DEFAULT 'public'
)
RETURNS TABLE(row_count BIGINT, table_size TEXT)
LANGUAGE SQL
SECURITY DEFINER
AS $$
    SELECT
        (xpath('/row/cnt/text()', query_to_xml(
            format('SELECT count(*) AS cnt FROM %I.%I', schema_name, table_name),
            true, false, ''
        )))[1]::text::BIGINT AS row_count,
        pg_size_pretty(pg_total_relation_size(format('%I.%I', schema_name, table_name))) AS table_size
    WHERE EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE tables.table_name = table_name
        AND tables.table_schema = schema_name
    );
$$;

GRANT EXECUTE ON FUNCTION get_table_stats(TEXT, TEXT) TO anon;
GRANT EXECUTE ON FUNCTION get_table_stats(TEXT, TEXT) TO authenticated;
