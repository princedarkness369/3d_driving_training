"""Read-only comparison of the ORM models with the live database.

Usage (from backend/): python check_schema.py
"""
import asyncio
import sys

from sqlalchemy import inspect

from app.core.database import Base, engine
from app.models import domain_models  # noqa: F401  (registers the tables)


def find_problems(connection) -> list[str]:
    inspector = inspect(connection)
    existing = set(inspector.get_table_names())
    problems: list[str] = []
    for table in Base.metadata.sorted_tables:
        if table.name not in existing:
            problems.append(f"missing table: {table.name}")
            continue
        actual = {column["name"]: column for column in inspector.get_columns(table.name)}
        expected = {column.name for column in table.columns}
        problems += [f"missing column: {table.name}.{name}" for name in sorted(expected - set(actual))]
        for name in sorted(set(actual) - expected):
            column = actual[name]
            if not column["nullable"] and column.get("default") is None:
                problems.append(f"unmapped required column: {table.name}.{name}")
    return problems


async def main() -> int:
    try:
        async with engine.connect() as connection:
            problems = await connection.run_sync(find_problems)
    finally:
        await engine.dispose()
    if problems:
        print("Schema differences found:")
        for problem in problems:
            print(f"  - {problem}")
        return 1
    print("All nine tables match the ORM models.")
    return 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
