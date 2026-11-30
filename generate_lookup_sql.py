"""Generate repeatable PostgreSQL scripts for application lookup lists."""
import os
import sys
from pathlib import Path

ROOT = Path(os.getenv('ESG_BACKEND_ROOT', r'D:\Biru\backend\backend_v2\esg-backend-main\esg-backend-main'))
sys.path.insert(0, str(ROOT / 'src'))
from constants import index as source
from generate_reference_data_sql import reset_seed_script

CATEGORIES = [
    ('Waste Types', 'waste_types', True),
    ('Product Types', 'product_types', True),
    ('Purchased Goods or Service Types', 'purchased_goods_or_services_types', True),
    ('Business Travel modes', 'business_travel_modes', True),
    ('Third party Travel Modes', 'third_party_travel_modes', True),
    ('Stationary Fuel Types', 'stationary_fuel_types', True),
    ('Mobile Fuel Types', 'mobile_fuel_types', True),
    ('Franchise Types', 'franchise_types', True),
    ('Process Emission Fuel Types', 'process_emission_fuel_types', True),
    ('Refrigerant Types', 'refrigerant_types', True),
    ('Investment Types', 'investment_types', True),
    ('Analysis Types', 'analysis_types', False),
    ('Leased Asset Types', 'leased_asset_types', False),
    ('Unit Types', 'unit_types', False),
    ('Fuel Unit Types', 'fuel_unit_types', False),
]


def literal(value):
    return "'" + str(value).replace("'", "''") + "'"


def generate():
    categories = ['-- Run before 06_lookup_values.sql. Existing rows are never overwritten.',
                  'BEGIN;', 'CREATE TABLE IF NOT EXISTS lookup_categories (name text PRIMARY KEY, display_order integer NOT NULL, expose_in_api boolean NOT NULL DEFAULT false, is_active boolean NOT NULL DEFAULT true);']
    values = ['-- Run after 05_lookup_categories.sql. Existing rows are never overwritten.',
              'BEGIN;', 'CREATE TABLE IF NOT EXISTS lookup_values (category_name text NOT NULL REFERENCES lookup_categories(name), value text NOT NULL, display_order integer NOT NULL, is_active boolean NOT NULL DEFAULT true, PRIMARY KEY (category_name, value));']
    for order, (name, attr, exposed) in enumerate(CATEGORIES, 1):
        categories.append(f'INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ({literal(name)}, {order}, {str(exposed).lower()}) ON CONFLICT (name) DO NOTHING;')
        seen = set()
        for value in getattr(source, attr):
            if value in seen:
                continue
            seen.add(value)
            values.append(f'INSERT INTO lookup_values (category_name, value, display_order) VALUES ({literal(name)}, {literal(value)}, {len(seen)}) ON CONFLICT (category_name, value) DO NOTHING;')
    return {
        '05_lookup_categories.sql': reset_seed_script('lookup_categories', categories, 'lookup_values'),
        '06_lookup_values.sql': reset_seed_script('lookup_values', values),
    }


if __name__ == '__main__':
    for name, content in generate().items():
        path = Path(__file__).resolve().parent / name
        path.write_text(content, encoding='utf-8', newline='\n')
        print(f'Wrote {path}')
