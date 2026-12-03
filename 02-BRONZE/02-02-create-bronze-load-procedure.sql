/* ============================================================================
   File: 02-02-create-bronze-load-procedure.sql

   Purpose:
   Define the manually triggered, SQL-only Bronze ingestion pipeline.

   Scope:
   Discover JSON files in the RAW stage, select only the next file whose
   filename/content-key pair has no successful MATCH run, load that single
   document, reconcile Stage against Bronze, and log the run and its steps.
   Existing raw payloads are never deleted or replaced.

   Selection order:
   METADATA$FILENAME ASC, then METADATA$FILE_LAST_MODIFIED ASC.
   One CALL processes at most one new file. A failed file remains eligible and
   will be retried first on the next CALL; later files wait behind it.

   Dataset: EV Population JSON documents with meta and data arrays
   Created at: 2026-12-03
   Created by: Marco Norbiato

   Prerequisites:
   - Run 02-00-create-raw-table.sql and 02-01-create-bronze-control.sql.
   - Upload JSON source files to STG_EV_CARS_RAW.

   Execution order: 02-02 (after 02-01)
   ============================================================================ */

CREATE OR REPLACE PROCEDURE EV_CARS.RAW.SP_LOAD_EV_POPULATION_BRONZE()
RETURNS VARIANT
LANGUAGE SQL
EXECUTE AS OWNER
AS
$$
DECLARE
  -- Correlate this invocation with its ordered event rows.
  V_RUN_ID VARCHAR DEFAULT UUID_STRING();
  V_EVENT_NUMBER NUMBER(38, 0) DEFAULT 0;

  -- Stage discovery results for the single next unprocessed JSON document.
  V_NEW_FILE_COUNT NUMBER(38, 0) DEFAULT 0;
  V_SOURCE_FILE VARCHAR;
  V_CONTENT_KEY VARCHAR;
  V_FILE_LAST_MODIFIED TIMESTAMP_NTZ;
  V_EXPECTED_RECORD_COUNT NUMBER(38, 0);
  V_EXPECTED_COLUMN_COUNT NUMBER(38, 0);
  V_SOURCE_DOCUMENT VARIANT;

  -- Values measured in Bronze and the run outcome written to the audit log.
  V_ACTUAL_RECORD_COUNT NUMBER(38, 0);
  V_ACTUAL_COLUMN_COUNT NUMBER(38, 0);
  V_BRONZE_DOCUMENT_COUNT NUMBER(38, 0);
  V_BRONZE_ROWS_INSERTED NUMBER(38, 0) DEFAULT 0;
  V_METADATA_ROWS_BACKFILLED NUMBER(38, 0) DEFAULT 0;
  V_RECONCILIATION_STATUS VARCHAR;
  V_RUN_STATUS VARCHAR DEFAULT 'RUNNING';

  -- Error details and a guard for unsupported JSON document structures.
  V_ERROR_MESSAGE VARCHAR;
  E_INVALID_SOURCE_DOCUMENT EXCEPTION
    (-20001, 'Selected JSON does not contain the expected EV Population meta and data arrays.');
BEGIN
  -- Open an audit row before looking for work. A run with no eligible files is
  -- recorded as NO_NEW_FILE rather than being mistaken for a failed load.
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
    (RUN_ID, PIPELINE_NAME, PROCEDURE_NAME, SOURCE_FILE, RUN_STATUS, STARTED_AT)
  VALUES
    (:V_RUN_ID, 'EV_POPULATION_BRONZE', 'SP_LOAD_EV_POPULATION_BRONZE',
     NULL, 'RUNNING', CURRENT_TIMESTAMP());

  -- Record the start of this automatic one-file discovery run.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'PROCEDURE_STARTED', 'STARTED', CURRENT_TIMESTAMP(),
         OBJECT_CONSTRUCT('selection', 'one new JSON file',
                          'order_by', 'METADATA$FILENAME ASC, METADATA$FILE_LAST_MODIFIED ASC');

  -- Count distinct JSON files without a successful MATCH run for the same
  -- filename and content key. This lets the bootstrap document receive its
  -- first governed run without inserting a duplicate raw payload.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'STAGE_DISCOVERY', 'STARTED', CURRENT_TIMESTAMP(),
         OBJECT_CONSTRUCT('file_type', 'JSON');

  SELECT COUNT(*)
    INTO :V_NEW_FILE_COUNT
  FROM (
    SELECT METADATA$FILENAME AS SOURCE_FILE,
           METADATA$FILE_CONTENT_KEY AS SOURCE_CONTENT_KEY,
           METADATA$FILE_LAST_MODIFIED AS SOURCE_FILE_LAST_MODIFIED
    FROM @EV_CARS.RAW.STG_EV_CARS_RAW
      (FILE_FORMAT => 'EV_CARS.RAW.FF_EV_CARS_JSON', PATTERN => '.*[.]json')
    GROUP BY METADATA$FILENAME,
             METADATA$FILE_CONTENT_KEY,
             METADATA$FILE_LAST_MODIFIED
  ) S
  WHERE NOT EXISTS (
    SELECT 1
    FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG OK
    WHERE OK.SOURCE_FILE = S.SOURCE_FILE
      AND OK.SOURCE_CONTENT_KEY = S.SOURCE_CONTENT_KEY
      AND OK.RUN_STATUS = 'SUCCEEDED'
      AND OK.RECONCILIATION_STATUS = 'MATCH'
  );

  -- Finish cleanly when all staged JSON content is already represented in Bronze.
  IF (V_NEW_FILE_COUNT = 0) THEN
    V_RUN_STATUS := 'NO_NEW_FILE';

    V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
    INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
      (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
    SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'STAGE_DISCOVERY', 'NO_NEW_FILE', CURRENT_TIMESTAMP(),
           OBJECT_CONSTRUCT('eligible_new_json_files', 0);

    UPDATE EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
    SET RUN_STATUS = :V_RUN_STATUS,
        FINISHED_AT = CURRENT_TIMESTAMP()
    WHERE RUN_ID = :V_RUN_ID;

    V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
    INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
      (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
    SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'PROCEDURE_FINISHED', :V_RUN_STATUS,
           CURRENT_TIMESTAMP(), OBJECT_CONSTRUCT('processed_files', 0);

    RETURN OBJECT_CONSTRUCT('run_id', V_RUN_ID,
                            'run_status', V_RUN_STATUS,
                            'source_file', NULL);
  END IF;

  -- Select exactly one eligible file in deterministic path and arrival order.
  SELECT S.SOURCE_FILE,
         S.SOURCE_CONTENT_KEY,
         S.SOURCE_FILE_LAST_MODIFIED
    INTO :V_SOURCE_FILE, :V_CONTENT_KEY, :V_FILE_LAST_MODIFIED
  FROM (
    SELECT METADATA$FILENAME AS SOURCE_FILE,
           METADATA$FILE_CONTENT_KEY AS SOURCE_CONTENT_KEY,
           METADATA$FILE_LAST_MODIFIED AS SOURCE_FILE_LAST_MODIFIED
    FROM @EV_CARS.RAW.STG_EV_CARS_RAW
      (FILE_FORMAT => 'EV_CARS.RAW.FF_EV_CARS_JSON', PATTERN => '.*[.]json')
    GROUP BY METADATA$FILENAME,
             METADATA$FILE_CONTENT_KEY,
             METADATA$FILE_LAST_MODIFIED
  ) S
  WHERE NOT EXISTS (
    SELECT 1
    FROM EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG OK
    WHERE OK.SOURCE_FILE = S.SOURCE_FILE
      AND OK.SOURCE_CONTENT_KEY = S.SOURCE_CONTENT_KEY
      AND OK.RUN_STATUS = 'SUCCEEDED'
      AND OK.RECONCILIATION_STATUS = 'MATCH'
  )
  ORDER BY S.SOURCE_FILE ASC, S.SOURCE_FILE_LAST_MODIFIED ASC
  LIMIT 1;

  -- Attach the selected file identity to the run before reading its payload.
  UPDATE EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
  SET SOURCE_FILE = :V_SOURCE_FILE,
      SOURCE_CONTENT_KEY = :V_CONTENT_KEY,
      SOURCE_FILE_LAST_MODIFIED = :V_FILE_LAST_MODIFIED
  WHERE RUN_ID = :V_RUN_ID;

  -- Read the selected document and its expected record/column counts from Stage.
  SELECT METADATA$FILENAME,
         METADATA$FILE_CONTENT_KEY,
         METADATA$FILE_LAST_MODIFIED,
         ARRAY_SIZE($1:data),
         ARRAY_SIZE($1:meta:view:columns),
         $1
    INTO :V_SOURCE_FILE, :V_CONTENT_KEY, :V_FILE_LAST_MODIFIED,
         :V_EXPECTED_RECORD_COUNT, :V_EXPECTED_COLUMN_COUNT, :V_SOURCE_DOCUMENT
  FROM @EV_CARS.RAW.STG_EV_CARS_RAW
    (FILE_FORMAT => 'EV_CARS.RAW.FF_EV_CARS_JSON', PATTERN => '.*[.]json')
  WHERE METADATA$FILENAME = :V_SOURCE_FILE
    AND METADATA$FILE_CONTENT_KEY = :V_CONTENT_KEY
  LIMIT 1;

  -- Reject a JSON file that is not the expected EV Population document shape.
  IF (NOT IS_OBJECT(V_SOURCE_DOCUMENT)
      OR NOT IS_ARRAY(V_SOURCE_DOCUMENT:data)
      OR NOT IS_ARRAY(V_SOURCE_DOCUMENT:meta:view:columns)) THEN
    RAISE E_INVALID_SOURCE_DOCUMENT;
  END IF;

  -- Store source-side counts and modification time in the run summary.
  UPDATE EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
  SET SOURCE_FILE = :V_SOURCE_FILE,
      SOURCE_CONTENT_KEY = :V_CONTENT_KEY,
      SOURCE_FILE_LAST_MODIFIED = :V_FILE_LAST_MODIFIED,
      EXPECTED_RECORD_COUNT = :V_EXPECTED_RECORD_COUNT,
      EXPECTED_COLUMN_COUNT = :V_EXPECTED_COLUMN_COUNT
  WHERE RUN_ID = :V_RUN_ID;

  -- Record that one file was selected and preserve its Stage metadata in the event log.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'STAGE_DISCOVERY', 'SUCCESS', CURRENT_TIMESTAMP(),
         OBJECT_CONSTRUCT('source_file', :V_SOURCE_FILE,
                          'content_key', :V_CONTENT_KEY,
                          'file_last_modified', :V_FILE_LAST_MODIFIED,
                          'eligible_new_json_files', :V_NEW_FILE_COUNT);

  -- Backfill metadata for the original manually loaded payload if it matches
  -- this exact staged JSON. The raw payload and original INGESTED_AT stay unchanged.
  UPDATE EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT
  SET SOURCE_CONTENT_KEY = :V_CONTENT_KEY,
      SOURCE_FILE_LAST_MODIFIED = :V_FILE_LAST_MODIFIED,
      SOURCE_RECORD_COUNT = :V_EXPECTED_RECORD_COUNT,
      SOURCE_COLUMN_COUNT = :V_EXPECTED_COLUMN_COUNT
  WHERE SOURCE_FILE = :V_SOURCE_FILE
    AND SOURCE_CONTENT_KEY IS NULL
    AND RAW_DOCUMENT = :V_SOURCE_DOCUMENT;
  V_METADATA_ROWS_BACKFILLED := SQLROWCOUNT;

  -- Mark the append step as running before inserting the selected source document.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'BRONZE_APPEND', 'STARTED', CURRENT_TIMESTAMP(),
         OBJECT_CONSTRUCT('content_key', :V_CONTENT_KEY);

  -- Append only when the content key is new. The MERGE is restricted to the
  -- single selected file, even when several JSON files are waiting in Stage.
  MERGE INTO EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT T
  USING (
    SELECT METADATA$FILENAME AS SOURCE_FILE,
           METADATA$FILE_CONTENT_KEY AS SOURCE_CONTENT_KEY,
           METADATA$FILE_LAST_MODIFIED AS SOURCE_FILE_LAST_MODIFIED,
           ARRAY_SIZE($1:data) AS SOURCE_RECORD_COUNT,
           ARRAY_SIZE($1:meta:view:columns) AS SOURCE_COLUMN_COUNT,
           $1 AS RAW_DOCUMENT
    FROM @EV_CARS.RAW.STG_EV_CARS_RAW
      (FILE_FORMAT => 'EV_CARS.RAW.FF_EV_CARS_JSON', PATTERN => '.*[.]json')
    WHERE METADATA$FILENAME = :V_SOURCE_FILE
      AND METADATA$FILE_CONTENT_KEY = :V_CONTENT_KEY
  ) S
  ON T.SOURCE_CONTENT_KEY = S.SOURCE_CONTENT_KEY
  WHEN NOT MATCHED THEN INSERT
    (SOURCE_FILE, INGESTED_AT, RAW_DOCUMENT, SOURCE_CONTENT_KEY,
     SOURCE_FILE_LAST_MODIFIED, SOURCE_RECORD_COUNT, SOURCE_COLUMN_COUNT)
  VALUES
    (S.SOURCE_FILE, CURRENT_TIMESTAMP(), S.RAW_DOCUMENT, S.SOURCE_CONTENT_KEY,
     S.SOURCE_FILE_LAST_MODIFIED, S.SOURCE_RECORD_COUNT, S.SOURCE_COLUMN_COUNT);
  V_BRONZE_ROWS_INSERTED := SQLROWCOUNT;

  -- Log whether a new document was appended or the existing bootstrap row matched.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'BRONZE_APPEND',
         IFF(:V_BRONZE_ROWS_INSERTED = 1 OR :V_METADATA_ROWS_BACKFILLED = 1,
             'SUCCESS', 'SKIPPED_DUPLICATE'),
         CURRENT_TIMESTAMP(),
         OBJECT_CONSTRUCT('new_documents', :V_BRONZE_ROWS_INSERTED,
                          'existing_rows_metadata_backfilled', :V_METADATA_ROWS_BACKFILLED);

  -- Start reconciliation between Stage counts and the retained Bronze payload.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'RECONCILIATION', 'STARTED', CURRENT_TIMESTAMP(),
         OBJECT_CONSTRUCT('expected_records', :V_EXPECTED_RECORD_COUNT,
                          'expected_columns', :V_EXPECTED_COLUMN_COUNT);

  -- Verify one Bronze document exists for this content key and its nested
  -- record/column counts match the values observed in Stage.
  SELECT COUNT(*),
         MAX(ARRAY_SIZE(RAW_DOCUMENT:data)),
         MAX(ARRAY_SIZE(RAW_DOCUMENT:meta:view:columns))
    INTO :V_BRONZE_DOCUMENT_COUNT, :V_ACTUAL_RECORD_COUNT, :V_ACTUAL_COLUMN_COUNT
  FROM EV_CARS.RAW.RAW_EV_POPULATION_DOCUMENT
  WHERE SOURCE_CONTENT_KEY = :V_CONTENT_KEY;

  -- Persist MATCH/NOT MATCH and determine the terminal run status.
  IF (V_BRONZE_DOCUMENT_COUNT = 1
      AND V_EXPECTED_RECORD_COUNT = V_ACTUAL_RECORD_COUNT
      AND V_EXPECTED_COLUMN_COUNT = V_ACTUAL_COLUMN_COUNT) THEN
    V_RECONCILIATION_STATUS := 'MATCH';
    V_RUN_STATUS := 'SUCCEEDED';
  ELSE
    V_RECONCILIATION_STATUS := 'NOT MATCH';
    V_RUN_STATUS := 'RECONCILIATION_FAILED';
  END IF;

  -- Add the expected and observed values to the ordered event timeline.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'RECONCILIATION', :V_RECONCILIATION_STATUS,
         CURRENT_TIMESTAMP(),
         OBJECT_CONSTRUCT('expected_records', :V_EXPECTED_RECORD_COUNT,
                          'actual_records', :V_ACTUAL_RECORD_COUNT,
                          'expected_columns', :V_EXPECTED_COLUMN_COUNT,
                          'actual_columns', :V_ACTUAL_COLUMN_COUNT,
                          'bronze_documents_for_content_key', :V_BRONZE_DOCUMENT_COUNT);

  -- Finish the run summary with duration endpoints, counts, insert result,
  -- reconciliation outcome, and final status.
  UPDATE EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
  SET SOURCE_FILE = :V_SOURCE_FILE,
      SOURCE_CONTENT_KEY = :V_CONTENT_KEY,
      SOURCE_FILE_LAST_MODIFIED = :V_FILE_LAST_MODIFIED,
      RUN_STATUS = :V_RUN_STATUS,
      FINISHED_AT = CURRENT_TIMESTAMP(),
      EXPECTED_RECORD_COUNT = :V_EXPECTED_RECORD_COUNT,
      ACTUAL_RECORD_COUNT = :V_ACTUAL_RECORD_COUNT,
      EXPECTED_COLUMN_COUNT = :V_EXPECTED_COLUMN_COUNT,
      ACTUAL_COLUMN_COUNT = :V_ACTUAL_COLUMN_COUNT,
      BRONZE_DOCUMENT_COUNT = :V_BRONZE_DOCUMENT_COUNT,
      BRONZE_ROWS_INSERTED = :V_BRONZE_ROWS_INSERTED,
      RECONCILIATION_STATUS = :V_RECONCILIATION_STATUS
  WHERE RUN_ID = :V_RUN_ID;

  -- Record the terminal event after updating the run summary.
  V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
  INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
    (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
  SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'PROCEDURE_FINISHED', :V_RUN_STATUS,
         CURRENT_TIMESTAMP(), OBJECT_CONSTRUCT('reconciliation', :V_RECONCILIATION_STATUS);

  RETURN OBJECT_CONSTRUCT(
    'run_id', V_RUN_ID,
    'run_status', V_RUN_STATUS,
    'source_file', V_SOURCE_FILE,
    'source_content_key', V_CONTENT_KEY,
    'source_file_last_modified', V_FILE_LAST_MODIFIED,
    'reconciliation', V_RECONCILIATION_STATUS,
    'expected_records', V_EXPECTED_RECORD_COUNT,
    'actual_records', V_ACTUAL_RECORD_COUNT,
    'bronze_rows_inserted', V_BRONZE_ROWS_INSERTED
  );

EXCEPTION
  WHEN OTHER THEN
    -- Keep the failing file eligible for a later retry by leaving it out of
    -- Bronze unless its append had already succeeded. Record the run failure.
    V_ERROR_MESSAGE := SQLERRM;
    V_RUN_STATUS := 'FAILED';

    UPDATE EV_CARS.RAW.BRONZE_PIPELINE_RUN_LOG
    SET SOURCE_FILE = :V_SOURCE_FILE,
        SOURCE_CONTENT_KEY = :V_CONTENT_KEY,
        SOURCE_FILE_LAST_MODIFIED = :V_FILE_LAST_MODIFIED,
        RUN_STATUS = :V_RUN_STATUS,
        FINISHED_AT = CURRENT_TIMESTAMP(),
        ERROR_MESSAGE = :V_ERROR_MESSAGE
    WHERE RUN_ID = :V_RUN_ID;

    V_EVENT_NUMBER := V_EVENT_NUMBER + 1;
    INSERT INTO EV_CARS.RAW.BRONZE_PIPELINE_EVENT_LOG
      (RUN_ID, EVENT_NUMBER, EVENT_NAME, EVENT_STATUS, EVENT_AT, DETAILS)
    SELECT :V_RUN_ID, :V_EVENT_NUMBER, 'PROCEDURE_FAILED', 'FAILED', CURRENT_TIMESTAMP(),
           OBJECT_CONSTRUCT('source_file', :V_SOURCE_FILE,
                            'error', :V_ERROR_MESSAGE);

    RETURN OBJECT_CONSTRUCT(
      'run_id', V_RUN_ID,
      'run_status', V_RUN_STATUS,
      'source_file', V_SOURCE_FILE,
      'error', V_ERROR_MESSAGE
    );
END;
$$;
