# Database Migrations

## Applying migrations

To apply the new migration that adds column values support:

1. Go to your Supabase project dashboard
2. Navigate to SQL Editor
3. Copy and paste the content of `002_add_column_values_function.sql`
4. Execute the SQL

Or use Supabase CLI:
```bash
supabase db push
```

## What's new in 002_add_column_values_function.sql

This migration adds a new function `get_column_distinct_values()` that retrieves unique values from text columns. This helps the LLM understand actual data in your database (e.g., if months are in Russian like "январь", "февраль" instead of English "January", "February").

The function is used automatically when loading schema to provide example values to the LLM.
