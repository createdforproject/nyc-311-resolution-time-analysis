    CREATE OR REPLACE VIEW nyc AS
    SELECT * FROM read_parquet('nyc_311_2024_2025.parquet')
    UNION ALL BY NAME
    SELECT * FROM read_parquet('nyc_2025.parquet');