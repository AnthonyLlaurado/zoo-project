# Zoo Database Project (INCS-445, Option B)

A zoo database that enforces who may see and change what. 

The database has five accounts with least-privilege rules applied, a restricted salary column, restricted vet treatment notes, and a
medication-order flow that separates requesting from approving.

A small Python program (`zoo\\\_cli.py`, using `zoo\\\_db.py`) adds and searches
records in any table, connecting as whichever role you choose. Running it as
each role shows what that role is allowed and not allowed to do.

## Required software

|Software|Version|
|-|-|
|PostgreSQL (with `psql`)|16 or newer (developed on 18)|
|Python|3.10 or newer|
|Git|any recent version|

## Setup from a fresh clone

### 1\. Get the code and install the dependencies

```bash
git clone <repository-url>
cd zoo-project
python -m venv venv
# Windows PowerShell:  .\\\\venv\\\\Scripts\\\\Activate.ps1
# macOS / Linux:       source venv/bin/activate
pip install -r requirements.txt
```

### 2\. Create an empty database

Run this as a PostgreSQL superuser:

```bash
psql -h localhost -U postgres -c "CREATE DATABASE zoo;"
```

### 3\. Provide your settings

Copy the sample file and fill in your own values..

```bash
cp .env.example .env        # Windows: Copy-Item .env.example .env
```

|Setting|Meaning|
|-|-|
|`DB\\\_HOST`, `DB\\\_PORT`, `DB\\\_NAME`|Where the database is|
|`ZOO\\\_OWNER\\\_PASSWORD`|Password to give the `zoo\\\_owner` account|
|`ZOO\\\_VISITOR\\\_PASSWORD`|Password for `zoo\\\_visitor`|
|`ZOO\\\_KEEPER\\\_PASSWORD`|Password for `zoo\\\_keeper`|
|`ZOO\\\_VET\\\_PASSWORD`|Password for `zoo\\\_vet`|
|`ZOO\\\_DIRECTOR\\\_PASSWORD`|Password for `zoo\\\_director`|

### 4\. Run the setup script

The script creates the tables, sample data, database accounts, and privileges.
It must run against an empty database and takes the passwords from variables,
so no password is stored in it. First load `.env` into your shell:

```bash
# macOS / Linux (bash)
set -a; . ./.env; set +a
```

```powershell
# Windows PowerShell
Get-Content .env | ForEach-Object { if ($\\\_ -match '^\\\\s\\\*(\\\[A-Z\\\_]+)=(.\\\*)$') { Set-Item -Path "env:$($matches\\\[1])" -Value $matches\\\[2] } }
```

Then run it as the PostgreSQL superuser:

```bash
psql -h localhost -U postgres -d zoo \\\\
  -v owner\\\_pw="$ZOO\\\_OWNER\\\_PASSWORD" \\\\
  -v visitor\\\_pw="$ZOO\\\_VISITOR\\\_PASSWORD" \\\\
  -v keeper\\\_pw="$ZOO\\\_KEEPER\\\_PASSWORD" \\\\
  -v vet\\\_pw="$ZOO\\\_VET\\\_PASSWORD" \\\\
  -v director\\\_pw="$ZOO\\\_DIRECTOR\\\_PASSWORD" \\\\
  -f db/setup.sql
```

(In PowerShell, write `$env:ZOO\\\_OWNER\\\_PASSWORD` and so on, use a backtick ```
at the end of each line instead of `\\\\`, and give the full path to `psql.exe`
if it is not on your PATH.) A successful run prints `CREATE TABLE`, `INSERT`,
`CREATE ROLE`, and `GRANT` lines and no errors.

To start over, drop the database and accounts, then repeat steps 2 and 4:

```bash
psql -h localhost -U postgres -c "DROP DATABASE zoo;" \\\\
  -c "DROP ROLE zoo\\\_owner, zoo\\\_visitor, zoo\\\_keeper, zoo\\\_vet, zoo\\\_director;"
```

## Using the add and search functions

The program reads `.env` itself, so no extra setup is needed. If a required
setting is missing it stops and names the missing setting.

```bash
# Search: python zoo\\\_cli.py search --role <role> \\\[--show col1,col2] <table> <column> <value>
python zoo\\\_cli.py search --role visitor --show name,species animals name Zuri

# Add:    python zoo\\\_cli.py add --role <role> <table> column=value \\\[column=value ...]
python zoo\\\_cli.py add --role keeper feeding\\\_logs animal\\\_id=3 keeper\\\_id=2 food=Mice
```

Roles: `owner`, `visitor`, `keeper`, `vet`, `director`. Tables: `users`,
`animals`, `feeding\\\_logs`, `treatment\\\_notes`, `medication\\\_orders`.
Table and column names are checked against an allow-list; values are passed to
PostgreSQL as parameters.

## Roles and database accounts

|Role|Database account|Can do|Cannot do|
|-|-|-|-|
|Visitor|`zoo\\\_visitor`|Read animals|Everything else|
|Keeper|`zoo\\\_keeper`|Read animals; read and add feeding logs|Treatment notes, medication orders, staff data|
|Veterinarian|`zoo\\\_vet`|Read animals; read and add treatment notes; add and read medication orders|Approve orders; staff data|
|Director|`zoo\\\_director`|Read animals; read staff data including salary (not `password\\\_hash`); read orders and approve or reject them|Create orders; read treatment notes|
|Owner|`zoo\\\_owner`|Read, add, and delete animals and feeding logs|Staff data, treatment notes, medication orders; create, alter, or drop anything|

## 

## Test Calls

|Role|Allowed|Denied|
|-|-|-|
|Visitor|`search --role visitor --show name,species animals name Zuri`|`search --role visitor users role keeper`|
|Keeper|`add --role keeper feeding\\\_logs animal\\\_id=3 keeper\\\_id=2 food=Mice`|`search --role keeper treatment\\\_notes animal\\\_id 4`|
|Vet|`add --role vet treatment\\\_notes animal\\\_id=1 vet\\\_id=4 "note=Routine check"`|`search --role vet users role keeper`|
|Director|`search --role director --show username,salary users role keeper`|`search --role director --show password\\\_hash users role keeper`|
|Owner|`add --role owner animals name=Rio species=Macaw habitat=Rainforest "bio=Loud and friendly"`|`search --role owner users role keeper`|

(Put `python zoo\\\_cli.py` in front of each.) Segregation of duties: the vet can
add medication orders but not approve them, and the director can approve them
but not add them; a database constraint also stops anyone approving their own
request.

## Security notes

* No password or secret is in the code or the repository. Settings come from
environment variables or a local `.env` file that .gitignore excludes.
.env.example holds placeholders only.
* The sample users store only Argon2id password hashes. This project has no
login; the hashes are sample data.
* Relationships verify job responsibilities: a feeding log must reference a user whose
role is keeper, a treatment note or medication request a veterinarian, and a medication
decision the director (checked by composite foreign keys on `users (user\\\_id, role)`).
* Values are always passed as query parameters. Table and column names are
validated against an allow-list before use.

