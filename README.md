# Zoo Database Project (INCS-445, Option B)

A fictional zoo whose database enforces who may see and change what. The
database has five accounts (one per organization role) with least-privilege
grants, a restricted salary column, restricted vet treatment notes, and a
medication-order flow that separates requesting from approving.

A small Python program (`zoo_cli.py`, using `zoo_db.py`) adds and searches
records in any table, connecting as whichever role you choose. Running it as
each role shows what that role is allowed and not allowed to do.

## Required software

| Software | Version |
|---|---|
| PostgreSQL (with `psql`) | 16 or newer (developed on 18) |
| Python | 3.10 or newer |
| Git | any recent version |

## Setup from a fresh clone

### 1. Get the code and install the dependencies

```bash
git clone <repository-url>
cd zoo-project
python -m venv venv
# Windows PowerShell:  .\venv\Scripts\Activate.ps1
# macOS / Linux:       source venv/bin/activate
pip install -r requirements.txt
```

### 2. Create an empty database

Run this as a PostgreSQL superuser (it will ask for that user's password):

```bash
psql -h localhost -U postgres -c "CREATE DATABASE zoo;"
```

### 3. Provide your settings

Copy the sample file and fill in your own values. `.env` is excluded from Git.

```bash
cp .env.example .env        # Windows: Copy-Item .env.example .env
```

| Setting | Meaning |
|---|---|
| `DB_HOST`, `DB_PORT`, `DB_NAME` | Where the database is (defaults: `localhost`, `5432`, `zoo`) |
| `ZOO_OWNER_PASSWORD` | Password to give the `zoo_owner` account |
| `ZOO_VISITOR_PASSWORD` | Password for `zoo_visitor` |
| `ZOO_KEEPER_PASSWORD` | Password for `zoo_keeper` |
| `ZOO_VET_PASSWORD` | Password for `zoo_vet` |
| `ZOO_DIRECTOR_PASSWORD` | Password for `zoo_director` |

Choose any passwords you like (letters, digits, and hyphens keep the commands
simple). The setup script creates the accounts with these passwords, and the
program later reads the same values from `.env`.

### 4. Run the setup script

The script creates the tables, sample data, database accounts, and privileges.
It must run against an empty database and takes the passwords from variables,
so no password is stored in it. First load `.env` into your shell:

```bash
# macOS / Linux (bash)
set -a; . ./.env; set +a
```

```powershell
# Windows PowerShell
Get-Content .env | ForEach-Object { if ($_ -match '^\s*([A-Z_]+)=(.*)$') { Set-Item -Path "env:$($matches[1])" -Value $matches[2] } }
```

Then run it as the PostgreSQL superuser:

```bash
psql -h localhost -U postgres -d zoo \
  -v owner_pw="$ZOO_OWNER_PASSWORD" \
  -v visitor_pw="$ZOO_VISITOR_PASSWORD" \
  -v keeper_pw="$ZOO_KEEPER_PASSWORD" \
  -v vet_pw="$ZOO_VET_PASSWORD" \
  -v director_pw="$ZOO_DIRECTOR_PASSWORD" \
  -f db/setup.sql
```

(In PowerShell, write `$env:ZOO_OWNER_PASSWORD` and so on, use a backtick `` ` ``
at the end of each line instead of `\`, and give the full path to `psql.exe`
if it is not on your PATH.) A successful run prints `CREATE TABLE`, `INSERT`,
`CREATE ROLE`, and `GRANT` lines and no errors.

To start over, drop the database and accounts, then repeat steps 2 and 4:

```bash
psql -h localhost -U postgres -c "DROP DATABASE zoo;" \
  -c "DROP ROLE zoo_owner, zoo_visitor, zoo_keeper, zoo_vet, zoo_director;"
```

## Using the add and search functions

The program reads `.env` itself, so no extra setup is needed. If a required
setting is missing it stops and names the missing setting.

```bash
# Search: python zoo_cli.py search --role <role> [--show col1,col2] <table> <column> <value>
python zoo_cli.py search --role visitor --show name,species animals name Zuri

# Add:    python zoo_cli.py add --role <role> <table> column=value [column=value ...]
python zoo_cli.py add --role keeper feeding_logs animal_id=3 keeper_id=2 food=Mice
```

Roles: `owner`, `visitor`, `keeper`, `vet`, `director`. Tables: `users`,
`animals`, `feeding_logs`, `treatment_notes`, `medication_orders`.
Table and column names are checked against an allow-list; values are passed to
PostgreSQL as parameters.

## Roles and database accounts

| Role | Database account | Can do | Cannot do |
|---|---|---|---|
| Visitor | `zoo_visitor` | Read animals | Everything else |
| Keeper | `zoo_keeper` | Read animals; read and add feeding logs | Treatment notes, medication orders, staff data |
| Veterinarian | `zoo_vet` | Read animals; read and add treatment notes; add and read medication orders | Approve orders; staff data |
| Director | `zoo_director` | Read animals; read staff data including salary (not `password_hash`); read orders and approve or reject them | Create orders; read treatment notes |
| Owner | `zoo_owner` | Read, add, and delete animals and feeding logs | Staff data, treatment notes, medication orders; create, alter, or drop anything |

No account is a superuser, and none can create, alter, or drop objects or
grant privileges.

## Allowed and denied calls for each role

| Role | Allowed | Denied |
|---|---|---|
| Visitor | `search --role visitor --show name,species animals name Zuri` | `search --role visitor users role keeper` |
| Keeper | `add --role keeper feeding_logs animal_id=3 keeper_id=2 food=Mice` | `search --role keeper treatment_notes animal_id 4` |
| Vet | `add --role vet treatment_notes animal_id=1 vet_id=4 "note=Routine check"` | `search --role vet users role keeper` |
| Director | `search --role director --show username,salary users role keeper` | `search --role director --show password_hash users role keeper` |
| Owner | `add --role owner animals name=Rio species=Macaw habitat=Rainforest "bio=Loud and friendly"` | `search --role owner users role keeper` |

(Put `python zoo_cli.py` in front of each.) Segregation of duties: the vet can
add medication orders but not approve them, and the director can approve them
but not add them; a database constraint also stops anyone approving their own
request.

## Automated check (GitHub Actions)

`.github/workflows/db-setup.yml` starts a test PostgreSQL database, runs
`db/setup.sql`, then runs allowed calls (which must succeed) and denied calls
(which must be refused). It reads the password only from the repository secret
`ZOO_DB_PASSWORD` (Settings > Secrets and variables > Actions).

## Security notes

- No password or secret is in the code or the repository. Settings come from
  environment variables or a local `.env` file that `.gitignore` excludes.
  `.env.example` holds placeholders only.
- The sample users store only Argon2id password hashes. This project has no
  login; the hashes are sample data.
- Relationships verify job responsibilities: a feeding log must reference a user whose
  role is keeper, a treatment note or medication request a veterinarian, and a medication
  decision the director (checked by composite foreign keys on `users (user_id, role)`).
- Values are always passed as query parameters. Table and column names are
  validated against an allow-list before use.

## Files

```
db/setup.sql        schema, sample data, database accounts and privileges
zoo_db.py           add_record and search_records functions
zoo_cli.py          command-line wrapper for the two functions
config.py           loads settings; stops with a clear message if missing
.env.example        sample settings with placeholder values
requirements.txt    Python dependencies
.github/workflows/  GitHub Actions workflow
```
