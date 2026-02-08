// Run once before loading data.

CREATE CONSTRAINT patient_id_unique IF NOT EXISTS
FOR (p:Patient)
REQUIRE p.patient_id IS UNIQUE;

CREATE CONSTRAINT provider_id_unique IF NOT EXISTS
FOR (p:Provider)
REQUIRE p.provider_id IS UNIQUE;

CREATE CONSTRAINT department_id_unique IF NOT EXISTS
FOR (d:Department)
REQUIRE d.department_id IS UNIQUE;
