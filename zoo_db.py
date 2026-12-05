import psycopg
from psycopg import sql
from psycopg.rows import dict_row

import config

ALLOWED_COLUMNS = {
    "users": ["user_id", "username", "password_hash", "role", "display_name",
              "email", "salary", "created_at"],
    "animals": ["animal_id", "name", "species", "habitat", "bio"],
    "feeding_logs": ["log_id", "animal_id", "keeper_id", "food", "notes",
                     "fed_at"],
    "treatment_notes": ["note_id", "animal_id", "vet_id", "note",
                        "created_at"],
    "medication_orders": ["order_id", "animal_id", "requested_by",
                          "medication", "reason", "status", "decided_by",
                          "requested_at", "decided_at"],
}


def get_connection(role):
    if role not in config.ROLE_SETTINGS:
        raise ValueError(f"Unknown role '{role}'.")
    account = config.ROLE_SETTINGS[role][0]
    return psycopg.connect(
        host=config.DB_HOST,
        port=config.DB_PORT,
        dbname=config.DB_NAME,
        user=account,
        password=config.password_for(role),
        connect_timeout=5,
        row_factory=dict_row,
    )


def _check_table(table):
    if table not in ALLOWED_COLUMNS:
        raise ValueError(f"Unknown table '{table}'.")


def _check_columns(table, columns):
    for column in columns:
        if column not in ALLOWED_COLUMNS[table]:
            raise ValueError(f"Unknown column '{column}' for table '{table}'.")


def add_record(role, table, values):

    _check_table(table)
    if not values:
        raise ValueError("Nothing to add: no column values were given.")
    _check_columns(table, values)

    query = sql.SQL("INSERT INTO {table} ({columns}) VALUES ({placeholders})").format(
        table=sql.Identifier(table),
        columns=sql.SQL(", ").join(sql.Identifier(c) for c in values),
        placeholders=sql.SQL(", ").join(sql.Placeholder() for _ in values),
    )
    with get_connection(role) as conn:
        cur = conn.execute(query, list(values.values()))
        return cur.rowcount


def search_records(role, table, column, value, show=None):

    _check_table(table)
    _check_columns(table, [column])
    show = show or ALLOWED_COLUMNS[table]
    _check_columns(table, show)

    query = sql.SQL("SELECT {shown} FROM {table} WHERE CAST({column} AS TEXT) = %s").format(
        shown=sql.SQL(", ").join(sql.Identifier(c) for c in show),
        table=sql.Identifier(table),
        column=sql.Identifier(column),
    )
    with get_connection(role) as conn:
        return conn.execute(query, (value,)).fetchall()
