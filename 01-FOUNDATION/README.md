# Foundation scripts

Run the scripts in this order:

1. `01-00-Foundation.sql` — create the resource monitor, warehouse, database, and core schemas.
2. `01-01-roles-grants.sql` — reserved for account-specific access-control setup.
3. `01-02-file-formats-stages.sql` — create the JSON file format and generic stage.
4. `01-03-session-context.sql` — set the working warehouse and schema.
5. `01-04-create-quarantine-schema.sql` — create the dedicated quarantine schema required by Silver.

The stage is deliberately format-neutral. Specify the file format at each operation that reads or loads a file. The current input is `ElectricVehiclePopulationData.json`, so the JSON file format is defined here.
