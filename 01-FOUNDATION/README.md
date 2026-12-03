# Foundation scripts

Run the scripts in this order:

1. `00-Foundation.sql` — resource monitor, warehouse, database, and core schemas.
2. `01-roles-grants.sql` — reserved for account-specific access-control setup.
3. `02-file-formats-stages.sql` — JSON file format and generic stage.
4. `03-session-context.sql` — sets the working warehouse and schema.

The stage is deliberately format-neutral. Specify the file format at each
operation that reads or loads a file. The current input is
`ElectricVehiclePopulationData.json`, so the JSON file format is defined here.
