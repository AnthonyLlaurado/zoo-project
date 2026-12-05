import argparse
import sys

import psycopg

import config
from zoo_db import add_record, search_records


def parse_pairs(pairs):
    values = {}
    for pair in pairs:
        if "=" not in pair:
            raise ValueError(f"'{pair}' is not in column=value form.")
        column, value = pair.split("=", 1)
        values[column] = value
    return values


def main():
    parser = argparse.ArgumentParser(description="Zoo database add and search.")
    commands = parser.add_subparsers(dest="command", required=True)
    roles = list(config.ROLE_SETTINGS)

    add = commands.add_parser("add", help="insert a record")
    add.add_argument("--role", required=True, choices=roles)
    add.add_argument("table")
    add.add_argument("pairs", nargs="+", metavar="column=value")

    search = commands.add_parser("search", help="find records")
    search.add_argument("--role", required=True, choices=roles)
    search.add_argument("--show", help="comma-separated columns to display")
    search.add_argument("table")
    search.add_argument("column")
    search.add_argument("value")

    args = parser.parse_args()

    try:
        if args.command == "add":
            count = add_record(args.role, args.table, parse_pairs(args.pairs))
            print(f"OK: {args.role} added {count} row to {args.table}.")
        else:
            show = args.show.split(",") if args.show else None
            rows = search_records(args.role, args.table, args.column,
                                  args.value, show)
            print(f"OK: {args.role} found {len(rows)} row(s) in {args.table}.")
            for row in rows:
                print("  ", row)
    except ValueError as err:
        sys.exit(f"Input problem: {err}")
    except psycopg.errors.InsufficientPrivilege as err:
        sys.exit(f"DENIED for role '{args.role}': {err.diag.message_primary}")
    except psycopg.Error as err:
        sys.exit(f"Database error for role '{args.role}': {err.diag.message_primary or 'connection failed'}")


if __name__ == "__main__":
    main()
