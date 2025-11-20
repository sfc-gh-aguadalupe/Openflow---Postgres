-- ============================================================================
-- Openflow SPCS PostgreSQL CDC - Complete Setup Script
-- ============================================================================
-- This script documents the complete setup process for Openflow SPCS with
-- PostgreSQL CDC, combining elements from both the SPCS quickstart and
-- PostgreSQL CDC quickstart guides.
--
-- Prerequisites:
--   - ACCOUNTADMIN role
--   - PostgreSQL database with logical replication enabled
--   - PostgreSQL configured with CDC publication
--   - Network connectivity between Snowflake and PostgreSQL
--
-- Execution Time: ~15-20 minutes (plus deployment/runtime creation via UI)
-- ============================================================================

USE ROLE ACCOUNTADMIN;

-- ============================================================================
-- PART 1: CORE OPENFLOW SPCS SETUP
-- ============================================================================
-- Reference: https://www.snowflake.com/en/developers/guides/getting-started-with-openflow-spcs/

-- Step 1.1: Create Openflow Admin Role
-- ----------------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS OPENFLOW_ADMIN;

-- Grant necessary account-level privileges for Openflow management
GRANT CREATE OPENFLOW DATA PLANE INTEGRATION ON ACCOUNT TO ROLE OPENFLOW_ADMIN;
GRANT CREATE OPENFLOW RUNTIME INTEGRATION ON ACCOUNT TO ROLE OPENFLOW_ADMIN;
GRANT CREATE COMPUTE POOL ON ACCOUNT TO ROLE OPENFLOW_ADMIN;
GRANT CREATE ROLE ON ACCOUNT TO ROLE OPENFLOW_ADMIN;

-- Grant role to ACCOUNTADMIN and current user
GRANT ROLE OPENFLOW_ADMIN TO ROLE ACCOUNTADMIN;
GRANT ROLE OPENFLOW_ADMIN TO USER IDENTIFIER(CURRENT_USER());

-- Step 1.2: Create Database, Schema, and Warehouse
-- ----------------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS OPENFLOW;
CREATE SCHEMA IF NOT EXISTS OPENFLOW.OPENFLOW;

CREATE OR REPLACE WAREHOUSE OPENFLOW_WH
    WITH
    WAREHOUSE_SIZE = 'SMALL'
    AUTO_SUSPEND = 120
    AUTO_RESUME = TRUE;

-- Step 1.3: Grant Database and Schema Privileges
-- ----------------------------------------------------------------------------
GRANT USAGE ON DATABASE OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT USAGE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT CREATE EVENT TABLE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT CREATE SCHEMA ON DATABASE OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT USAGE, OPERATE ON WAREHOUSE OPENFLOW_WH TO ROLE OPENFLOW_ADMIN;

-- Step 1.4: Enable BCR Bundle 2025_06
-- ----------------------------------------------------------------------------
-- Check status first
CALL SYSTEM$BEHAVIOR_CHANGE_BUNDLE_STATUS('2025_06');

-- Enable if disabled (run this if needed)
-- CALL SYSTEM$ENABLE_BEHAVIOR_CHANGE_BUNDLE('2025_06');

-- Step 1.5: Change Default User Role
-- ----------------------------------------------------------------------------
-- CRITICAL: Openflow requires non-ACCOUNTADMIN default role for runtime access
ALTER USER IDENTIFIER(CURRENT_USER()) SET DEFAULT_ROLE = 'OPENFLOW_ADMIN';

-- ============================================================================
-- PART 2: POSTGRESQL CDC SETUP
-- ============================================================================
-- Reference: PostgreSQL CDC Quickstart Guide

-- Step 2.1: Create Network Rule for PostgreSQL
-- ----------------------------------------------------------------------------
USE ROLE OPENFLOW_ADMIN;
USE DATABASE OPENFLOW;

-- Create schema for network rules if needed
CREATE SCHEMA IF NOT EXISTS OPENFLOW.NETWORKS;

-- Create network rule for PostgreSQL endpoint
-- IMPORTANT: Replace with your actual PostgreSQL endpoint
CREATE OR REPLACE NETWORK RULE OPENFLOW.NETWORKS.postgres_network_rule
  MODE = EGRESS
  TYPE = HOST_PORT
  VALUE_LIST = ('<YOUR-POSTGRES-HOST>:5432');  -- e.g., 'mydb.abc123.us-east-1.rds.amazonaws.com:5432'

-- Step 2.2: Create External Access Integration
-- ----------------------------------------------------------------------------
USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE EXTERNAL ACCESS INTEGRATION QUICKSTART_PGCDC_ACCESS
  ALLOWED_NETWORK_RULES = (
    OPENFLOW.NETWORKS.postgres_network_rule
  )
  ENABLED = TRUE
  COMMENT = 'OpenFlow SPCS runtime access for PostgreSQL CDC';

-- Step 2.3: Create Event Table
-- ----------------------------------------------------------------------------
USE ROLE OPENFLOW_ADMIN;
USE WAREHOUSE OPENFLOW_WH;
USE DATABASE OPENFLOW;
USE SCHEMA OPENFLOW;

CREATE EVENT TABLE IF NOT EXISTS OPENFLOW.OPENFLOW.EVENTS
  COMMENT = 'Event table for Openflow deployment logging and monitoring';

-- ============================================================================
-- PART 3: MANUAL STEP - CREATE DEPLOYMENT VIA SNOWSIGHT UI
-- ============================================================================
-- You MUST complete this step manually in Snowsight:
--
-- 1. Navigate to: Data → Openflow → Launch Openflow
-- 2. Go to "Deployments" tab
-- 3. Click "+ Create deployment"
-- 4. Configure:
--    - Click "Next" on Prerequisites
--    - Deploy to: Snowflake (not AWS BYOC)
--    - Deployment name: SPCS_DEPLOYMENT_1 (or your choice)
--    - Click "Create Deployment"
-- 5. Wait 5-10 minutes for deployment to become "Active"
--
-- After deployment is active, get the deployment UUID:
USE ROLE OPENFLOW_ADMIN;
SHOW OPENFLOW DATA PLANE INTEGRATIONS;
-- Note the integration name (e.g., OPENFLOW_DATAPLANE_<UUID>)

-- ============================================================================
-- PART 4: LINK EVENT TABLE TO DEPLOYMENT
-- ============================================================================
-- Replace <DEPLOYMENT_UUID> with actual UUID from above
USE ROLE OPENFLOW_ADMIN;

ALTER OPENFLOW DATA PLANE INTEGRATION OPENFLOW_DATAPLANE_<DEPLOYMENT_UUID>
SET EVENT_TABLE = 'OPENFLOW.OPENFLOW.EVENTS';

-- ============================================================================
-- PART 5: CREATE RUNTIME ROLE AND GRANT PERMISSIONS
-- ============================================================================
-- Reference: Critical permissions for Snowpipe Streaming (CDC)

USE ROLE OPENFLOW_ADMIN;

-- Step 5.1: Create Runtime Role
-- ----------------------------------------------------------------------------
-- Replace deployment and runtime names as needed
CREATE ROLE IF NOT EXISTS OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- Grant runtime role to OPENFLOW_ADMIN for management
GRANT ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 TO ROLE OPENFLOW_ADMIN;

-- Grant runtime role to user
GRANT ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 TO USER IDENTIFIER(CURRENT_USER());

-- Step 5.2: Grant Runtime Privileges
-- ----------------------------------------------------------------------------
USE ROLE ACCOUNTADMIN;

-- Database and schema access
GRANT USAGE ON DATABASE OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT USAGE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT CREATE SCHEMA ON DATABASE OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- Table creation and management
GRANT CREATE TABLE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT CREATE VIEW ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT CREATE STAGE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- Warehouse usage
GRANT USAGE, OPERATE ON WAREHOUSE OPENFLOW_WH TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- Event table access
GRANT INSERT ON EVENT TABLE OPENFLOW.OPENFLOW.EVENTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT SELECT ON EVENT TABLE OPENFLOW.OPENFLOW.EVENTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- External Access Integration
GRANT USAGE ON INTEGRATION QUICKSTART_PGCDC_ACCESS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- Step 5.3: Grant OWNERSHIP (CRITICAL for Snowpipe Streaming/CDC)
-- ----------------------------------------------------------------------------
-- This is the key permission that enables Snowpipe Streaming to work
-- Reference: 1.snowflake_setup.sql lines 32-33

GRANT OWNERSHIP ON DATABASE OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 COPY CURRENT GRANTS;

-- Step 5.4: Grant MANAGE GRANTS (for self-management)
-- ----------------------------------------------------------------------------
GRANT MANAGE GRANTS ON ACCOUNT TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- ============================================================================
-- PART 6: MANUAL STEP - CREATE RUNTIME VIA SNOWSIGHT UI
-- ============================================================================
-- You MUST complete this step manually in Snowsight:
--
-- 1. Navigate to: Data → Openflow → Launch Openflow
-- 2. Go to "Runtimes" tab
-- 3. Click "+ Create Runtime"
-- 4. Configure:
--    - Select Deployment: SPCS_DEPLOYMENT_1
--    - Runtime Name: SPCS_DEPLOYMENT_1_RUNTIME1 (or your choice)
--    - Node Type: MEDIUM
--    - Min Nodes: 1
--    - Max Nodes: 3
--    - Runtime Role: OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1
--    - External Access Integrations: QUICKSTART_PGCDC_ACCESS
-- 5. Click "Create"
-- 6. Wait 5-10 minutes for runtime to become "Active"
--
-- ============================================================================
-- PART 7: GRANT PERMISSIONS ON CDC SCHEMA (After Connector Creates It)
-- ============================================================================
-- The connector will create a schema (e.g., "healthcare") when it starts.
-- After tables are created but before data flows, grant ownership:

USE ROLE ACCOUNTADMIN;

-- Replace "healthcare" with your actual schema name
GRANT OWNERSHIP ON SCHEMA OPENFLOW."healthcare" TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 COPY CURRENT GRANTS;
GRANT OWNERSHIP ON ALL TABLES IN SCHEMA OPENFLOW."healthcare" TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 COPY CURRENT GRANTS;
GRANT ALL PRIVILEGES ON FUTURE TABLES IN SCHEMA OPENFLOW."healthcare" TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- ============================================================================
-- PART 8: VERIFICATION
-- ============================================================================
USE ROLE OPENFLOW_ADMIN;

-- Verify roles
SHOW ROLES LIKE 'OPENFLOW%';

-- Verify database and schemas
USE DATABASE OPENFLOW;
SHOW SCHEMAS;

-- Verify warehouse
SHOW WAREHOUSES LIKE 'OPENFLOW_WH';

-- Verify integrations
SHOW INTEGRATIONS LIKE 'QUICKSTART_PGCDC_ACCESS';
SHOW OPENFLOW DATA PLANE INTEGRATIONS;

-- Verify grants to runtime role
SHOW GRANTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- Check for CDC data
SELECT 
    table_schema, 
    table_name,
    row_count,
    bytes
FROM OPENFLOW.INFORMATION_SCHEMA.TABLES 
WHERE table_schema NOT IN ('INFORMATION_SCHEMA', 'PUBLIC', 'OPENFLOW', 'NETWORKS')
ORDER BY table_name;

-- ============================================================================
-- SETUP COMPLETE!
-- ============================================================================
-- Next Steps:
--   1. Add PostgreSQL CDC connector via Openflow UI
--   2. Configure connector with PostgreSQL connection details
--   3. Start connector and monitor initial snapshot
--   4. Verify data is flowing with CDC changes
--
-- Troubleshooting:
--   - If authorization errors occur, ensure runtime role has OWNERSHIP
--   - If default role issues, ensure user default role is not ACCOUNTADMIN
--   - Check event table for connector logs: SELECT * FROM OPENFLOW.OPENFLOW.EVENTS ORDER BY TIMESTAMP DESC LIMIT 100;
-- ============================================================================

