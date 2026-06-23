#!/bin/bash
set -e

# This script runs as the postgres user
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    CREATE TABLE IF NOT EXISTS employees (
        id SERIAL PRIMARY KEY,
        name VARCHAR(100) NOT NULL,
        email VARCHAR(100) UNIQUE NOT NULL,
        department VARCHAR(50) NOT NULL,
        salary NUMERIC(10, 2) NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );

    INSERT INTO employees (name, email, department, salary) VALUES
        ('Rajesh Kumar', 'rajesh.kumar@company.com', 'Engineering', 85000),
        ('Priya Singh', 'priya.singh@company.com', 'Product', 78000),
        ('Amit Patel', 'amit.patel@company.com', 'Engineering', 82000),
        ('Sneha Gupta', 'sneha.gupta@company.com', 'Marketing', 70000),
        ('Vikram Sharma', 'vikram.sharma@company.com', 'Finance', 76000),
        ('Anaya Desai', 'anaya.desai@company.com', 'Engineering', 88000),
        ('Rohan Verma', 'rohan.verma@company.com', 'Sales', 72000),
        ('Neha Nair', 'neha.nair@company.com', 'HR', 68000)
    ON CONFLICT DO NOTHING;

    CREATE INDEX IF NOT EXISTS idx_employees_department ON employees(department);
    CREATE INDEX IF NOT EXISTS idx_employees_email ON employees(email);
EOSQL
