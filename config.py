import os
import sys

from dotenv import load_dotenv

load_dotenv()
REQUIRED_VARS = ["DB_HOST", "DB_PORT", "DB_NAME"]

missing = [name for name in REQUIRED_VARS if not os.environ.get(name)]
if missing:
    sys.exit(
        "Cannot start: missing required settings: "
        + ", ".join(missing)
        + ". Copy .env.example to .env and fill in every value."
    )

DB_HOST = os.environ["DB_HOST"]
DB_PORT = os.environ["DB_PORT"]
DB_NAME = os.environ["DB_NAME"]

ROLE_SETTINGS = {
    "owner": ("zoo_owner", "ZOO_OWNER_PASSWORD"),
    "visitor": ("zoo_visitor", "ZOO_VISITOR_PASSWORD"),
    "keeper": ("zoo_keeper", "ZOO_KEEPER_PASSWORD"),
    "vet": ("zoo_vet", "ZOO_VET_PASSWORD"),
    "director": ("zoo_director", "ZOO_DIRECTOR_PASSWORD"),
}


def password_for(role):
    env_name = ROLE_SETTINGS[role][1]
    value = os.environ.get(env_name)
    if not value:
        sys.exit(
            f"Cannot connect as '{role}': the setting {env_name} is missing. "
            "Copy .env.example to .env and fill it in."
        )
    return value
