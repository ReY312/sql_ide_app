-- Create function to get distinct values from a column (for categorical data)
CREATE OR REPLACE FUNCTION get_column_distinct_values(
    table_name TEXT,
    column_name TEXT,
    max_values INTEGER DEFAULT 20
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    result JSONB;
BEGIN
    EXECUTE format(
        'SELECT jsonb_agg(value) FROM (
            SELECT DISTINCT %I as value
            FROM %I
            WHERE %I IS NOT NULL
            LIMIT %s
        ) AS t',
        column_name,
        table_name,
        column_name,
        max_values
    ) INTO result;

    RETURN COALESCE(result, '[]'::jsonb);
EXCEPTION
    WHEN OTHERS THEN
        RETURN jsonb_build_object('error', SQLERRM);
END;
$$;

GRANT EXECUTE ON FUNCTION get_column_distinct_values(TEXT, TEXT, INTEGER) TO anon;
GRANT EXECUTE ON FUNCTION get_column_distinct_values(TEXT, TEXT, INTEGER) TO authenticated;
