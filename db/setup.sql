\set ON_ERROR_STOP on

-- ---------------------------------------------------------------------
-- 1. Tables (5)
-- ---------------------------------------------------------------------

CREATE TABLE users (
    user_id       SERIAL PRIMARY KEY,
    username      VARCHAR(30)  NOT NULL UNIQUE,
    password_hash TEXT         NOT NULL,
    role          VARCHAR(12)  NOT NULL DEFAULT 'visitor'
                  CHECK (role IN ('visitor', 'keeper', 'veterinarian', 'director', 'owner')),
    display_name  VARCHAR(60)  NOT NULL,
    email         VARCHAR(120),
    salary        NUMERIC(10,2) CHECK (salary IS NULL OR salary >= 0),
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    UNIQUE (user_id, role)
);

CREATE TABLE animals (
    animal_id SERIAL PRIMARY KEY,
    name      VARCHAR(40)  NOT NULL,
    species   VARCHAR(60)  NOT NULL,
    habitat   VARCHAR(60)  NOT NULL,
    bio       TEXT         NOT NULL
);

CREATE TABLE feeding_logs (
    log_id    SERIAL PRIMARY KEY,
    animal_id INTEGER      NOT NULL REFERENCES animals(animal_id),
    keeper_id INTEGER      NOT NULL,
    keeper_role VARCHAR(12) NOT NULL DEFAULT 'keeper' CHECK (keeper_role = 'keeper'),
    food      VARCHAR(80)  NOT NULL,
    notes     VARCHAR(300),
    fed_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    FOREIGN KEY (keeper_id, keeper_role) REFERENCES users (user_id, role)
);

CREATE TABLE treatment_notes (
    note_id    SERIAL PRIMARY KEY,
    animal_id  INTEGER     NOT NULL REFERENCES animals(animal_id),
    vet_id     INTEGER     NOT NULL,
    vet_role   VARCHAR(12) NOT NULL DEFAULT 'veterinarian' CHECK (vet_role = 'veterinarian'),
    note       TEXT        NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    FOREIGN KEY (vet_id, vet_role) REFERENCES users (user_id, role)
);

CREATE TABLE medication_orders (
    order_id     SERIAL PRIMARY KEY,
    animal_id    INTEGER      NOT NULL REFERENCES animals(animal_id),
    requested_by INTEGER      NOT NULL,
    requested_by_role VARCHAR(12) NOT NULL DEFAULT 'veterinarian' CHECK (requested_by_role = 'veterinarian'),
    medication   VARCHAR(80)  NOT NULL,
    reason       VARCHAR(300) NOT NULL,
    status       VARCHAR(10)  NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending', 'approved', 'rejected')),
    decided_by   INTEGER,
  
    decided_by_role VARCHAR(12) GENERATED ALWAYS AS
        (CASE WHEN decided_by IS NULL THEN NULL ELSE 'director' END) STORED,
    requested_at TIMESTAMPTZ  NOT NULL DEFAULT now(),
    decided_at   TIMESTAMPTZ,

    FOREIGN KEY (requested_by, requested_by_role) REFERENCES users (user_id, role),
    FOREIGN KEY (decided_by, decided_by_role)     REFERENCES users (user_id, role),
    CONSTRAINT no_self_approval CHECK (decided_by IS NULL OR decided_by <> requested_by),

    CONSTRAINT decision_recorded CHECK (
        (status = 'pending'  AND decided_by IS NULL AND decided_at IS NULL) OR
        (status <> 'pending' AND decided_by IS NOT NULL AND decided_at IS NOT NULL)
    )
);

-- ---------------------------------------------------------------------
-- 2. Sample data. 
-- ---------------------------------------------------------------------

INSERT INTO users (username, password_hash, role, display_name, email, salary) VALUES
('visitor_jo',      '$argon2id$v=19$m=65536,t=3,p=4$4pDT6mxMGV9oeg+vB+Y2gw$YCz3xc6251qexAOc4MDXGYXhNIX4kE0ty8JfsL7aNfo', 'visitor',      'Jo Park',        'jo@example.com',     NULL),
('keeper_sam',      '$argon2id$v=19$m=65536,t=3,p=4$EJrOAodoQp7u9v6UhRm2bA$ELWb+ez1f1Ng0PZ/uHPnVU5JBfV6artP9/22vLTLptY', 'keeper',       'Sam Okafor',     'sam@example.com',    41000.00),
('keeper_ana',      '$argon2id$v=19$m=65536,t=3,p=4$Kt2Aj0+OsJjTkkC9VweElQ$jWhFDBVLzeUitoeVmpr3TeeBoewEYmt8ULOCk893nbA', 'keeper',       'Ana Ruiz',       'ana@example.com',    42500.00),
('vet_lee',         '$argon2id$v=19$m=65536,t=3,p=4$menOSrbwwpf2dLOBl0YDZw$wyXOXyuI3uKJWfWwxBiKAYe2sbJDhrx8wRDBzNmVkTQ', 'veterinarian', 'Dr. Kim Lee',    'lee@example.com',    88000.00),
('director_morgan', '$argon2id$v=19$m=65536,t=3,p=4$UWFjA5WsXy21qYiFzku2BA$t3XSggsT2Z9fv4LFBgjyEikfI+6mAid3OKlvhCvNRSM', 'director',      'Morgan Blake',   'morgan@example.com', 105000.00),
('owner_riley',     '$argon2id$v=19$m=65536,t=3,p=4$QQSW8Y/thrt8zQN5GTaraw$+iIuRfvCrPMtW0ItiuT4wERC/ts5jKzsdNHoajF4ang', 'owner', 'Riley Chen', 'riley@example.com', NULL);

INSERT INTO animals (name, species, habitat, bio) VALUES
('Zuri',  'Reticulated giraffe', 'African Savanna', 'Zuri is the tallest member of our herd and loves acacia leaves.'),
('Bao',   'Red panda',           'Himalayan Forest', 'Bao is a curious climber who is most active at dusk.'),
('Ember', 'Red-tailed hawk',     'Raptor Ridge',    'Ember was rescued as a chick and now helps teach visitors about raptors.'),
('Moss',  'Aldabra tortoise',    'Island Garden',   'Moss is over 60 years old and enjoys sunbathing near the pond.'),
('Pip',   'Fennec fox',          'Desert House',    'Pip has the largest ears-to-body ratio of any fox at the zoo.');

INSERT INTO feeding_logs (animal_id, keeper_id, food, notes) VALUES
((SELECT animal_id FROM animals WHERE name = 'Zuri'), (SELECT user_id FROM users WHERE username = 'keeper_sam'), 'Acacia browse and alfalfa', 'Ate everything'),
((SELECT animal_id FROM animals WHERE name = 'Bao'),  (SELECT user_id FROM users WHERE username = 'keeper_ana'), 'Bamboo and apple slices',  'Left some bamboo');

INSERT INTO treatment_notes (animal_id, vet_id, note) VALUES
((SELECT animal_id FROM animals WHERE name = 'Moss'), (SELECT user_id FROM users WHERE username = 'vet_lee'), 'Routine shell check. Slight dryness on rear scutes; recheck in two weeks.');

INSERT INTO medication_orders (animal_id, requested_by, medication, reason) VALUES
((SELECT animal_id FROM animals WHERE name = 'Bao'), (SELECT user_id FROM users WHERE username = 'vet_lee'), 'Ivermectin (oral)', 'Parasite treatment after fecal test');

INSERT INTO medication_orders (animal_id, requested_by, medication, reason, status, decided_by, decided_at) VALUES
((SELECT animal_id FROM animals WHERE name = 'Moss'),
 (SELECT user_id FROM users WHERE username = 'vet_lee'),
 'Topical antifungal', 'Dry scutes, possible fungal cause', 'approved',
 (SELECT user_id FROM users WHERE username = 'director_morgan'), now());

-- ---------------------------------------------------------------------
-- 3. Database accounts (none is a superuser; none can create objects)
-- ---------------------------------------------------------------------

CREATE ROLE zoo_owner    LOGIN PASSWORD :'owner_pw'    NOSUPERUSER NOCREATEDB NOCREATEROLE;
CREATE ROLE zoo_visitor  LOGIN PASSWORD :'visitor_pw'  NOSUPERUSER NOCREATEDB NOCREATEROLE;
CREATE ROLE zoo_keeper   LOGIN PASSWORD :'keeper_pw'   NOSUPERUSER NOCREATEDB NOCREATEROLE;
CREATE ROLE zoo_vet      LOGIN PASSWORD :'vet_pw'      NOSUPERUSER NOCREATEDB NOCREATEROLE;
CREATE ROLE zoo_director LOGIN PASSWORD :'director_pw' NOSUPERUSER NOCREATEDB NOCREATEROLE;

REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES    IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;

GRANT USAGE ON SCHEMA public TO zoo_owner, zoo_visitor, zoo_keeper, zoo_vet, zoo_director;

-- Owner: manages animal records and feeding logs (read, add, remove).
GRANT SELECT, INSERT, DELETE ON animals TO zoo_owner;
GRANT USAGE ON SEQUENCE animals_animal_id_seq TO zoo_owner;
GRANT SELECT, INSERT, DELETE ON feeding_logs TO zoo_owner;
GRANT USAGE ON SEQUENCE feeding_logs_log_id_seq TO zoo_owner;

-- Visitors: public animal information only.
GRANT SELECT ON animals TO zoo_visitor;

-- Keepers: read animals, read and add feeding logs.
GRANT SELECT ON animals TO zoo_keeper;
GRANT SELECT, INSERT ON feeding_logs TO zoo_keeper;
GRANT USAGE ON SEQUENCE feeding_logs_log_id_seq TO zoo_keeper;

-- Veterinarians: read animals, read and write treatment notes,
-- request and view medication orders.
GRANT SELECT ON animals TO zoo_vet;
GRANT SELECT, INSERT ON treatment_notes TO zoo_vet;
GRANT USAGE ON SEQUENCE treatment_notes_note_id_seq TO zoo_vet;
GRANT SELECT, INSERT ON medication_orders TO zoo_vet;
GRANT USAGE ON SEQUENCE medication_orders_order_id_seq TO zoo_vet;

-- Director: read animals, see staff (including salary), and decide orders.
GRANT SELECT ON animals TO zoo_director;
GRANT SELECT (user_id, username, role, display_name, salary) ON users TO zoo_director;
GRANT SELECT ON medication_orders TO zoo_director;
GRANT UPDATE (status, decided_by, decided_at) ON medication_orders TO zoo_director;
