# Openflow SPCS PostgreSQL CDC - Step-by-Step Setup

Follow these steps in order. Total time: ~45 minutes.

---

## Prerequisites Checklist

Before starting, ensure you have:

- [ ] Snowflake account (production, not trial)
- [ ] ACCOUNTADMIN role access
- [ ] Snowflake CLI (`snow`) installed and configured
- [ ] PostgreSQL database with logical replication enabled
- [ ] PostgreSQL CDC publication created
- [ ] PostgreSQL connection details (host, port, username, password)

---

## STEP 1: Core Openflow Setup (SQL) - 5 minutes

**Run in Snowflake CLI:**

```bash
snow sql -c <your-connection> -f OPENFLOW_SPCS_SETUP_SCRIPT.sql
```

**Or execute this SQL:**

```sql
USE ROLE ACCOUNTADMIN;

-- Create admin role
CREATE ROLE IF NOT EXISTS OPENFLOW_ADMIN;
GRANT CREATE OPENFLOW DATA PLANE INTEGRATION ON ACCOUNT TO ROLE OPENFLOW_ADMIN;
GRANT CREATE OPENFLOW RUNTIME INTEGRATION ON ACCOUNT TO ROLE OPENFLOW_ADMIN;
GRANT CREATE COMPUTE POOL ON ACCOUNT TO ROLE OPENFLOW_ADMIN;
GRANT CREATE ROLE ON ACCOUNT TO ROLE OPENFLOW_ADMIN;
GRANT ROLE OPENFLOW_ADMIN TO ROLE ACCOUNTADMIN;
GRANT ROLE OPENFLOW_ADMIN TO USER IDENTIFIER(CURRENT_USER());

-- Create database and warehouse
CREATE DATABASE IF NOT EXISTS OPENFLOW;
CREATE SCHEMA IF NOT EXISTS OPENFLOW.OPENFLOW;
CREATE OR REPLACE WAREHOUSE OPENFLOW_WH
    WITH WAREHOUSE_SIZE = 'SMALL' AUTO_SUSPEND = 120 AUTO_RESUME = TRUE;

-- Grant permissions
GRANT USAGE ON DATABASE OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT USAGE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT CREATE EVENT TABLE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT CREATE SCHEMA ON DATABASE OPENFLOW TO ROLE OPENFLOW_ADMIN;
GRANT USAGE, OPERATE ON WAREHOUSE OPENFLOW_WH TO ROLE OPENFLOW_ADMIN;

-- Enable BCR bundle
CALL SYSTEM$BEHAVIOR_CHANGE_BUNDLE_STATUS('2025_06');
-- If disabled, run: CALL SYSTEM$ENABLE_BEHAVIOR_CHANGE_BUNDLE('2025_06');

-- CRITICAL: Change default role
ALTER USER IDENTIFIER(CURRENT_USER()) SET DEFAULT_ROLE = 'OPENFLOW_ADMIN';
```

✅ **Checkpoint:** Verify by running:
```sql
SHOW ROLES LIKE 'OPENFLOW_ADMIN';
SHOW DATABASES LIKE 'OPENFLOW';
```

---

## STEP 2: PostgreSQL Network Setup (SQL) - 2 minutes

```sql
USE ROLE OPENFLOW_ADMIN;
USE DATABASE OPENFLOW;

-- Create network schema
CREATE SCHEMA IF NOT EXISTS OPENFLOW.NETWORKS;

-- Create network rule - REPLACE WITH YOUR POSTGRESQL HOST
CREATE OR REPLACE NETWORK RULE OPENFLOW.NETWORKS.postgres_network_rule
  MODE = EGRESS
  TYPE = HOST_PORT
  VALUE_LIST = ('YOUR-POSTGRES-HOST:5432');

-- Create external access integration
USE ROLE ACCOUNTADMIN;
CREATE OR REPLACE EXTERNAL ACCESS INTEGRATION QUICKSTART_PGCDC_ACCESS
  ALLOWED_NETWORK_RULES = (OPENFLOW.NETWORKS.postgres_network_rule)
  ENABLED = TRUE
  COMMENT = 'OpenFlow SPCS runtime access for PostgreSQL CDC';

-- Create event table
USE ROLE OPENFLOW_ADMIN;
USE WAREHOUSE OPENFLOW_WH;
CREATE EVENT TABLE IF NOT EXISTS OPENFLOW.OPENFLOW.EVENTS
  COMMENT = 'Event table for Openflow deployment logging and monitoring';
```

✅ **Checkpoint:** Verify by running:
```sql
SHOW INTEGRATIONS LIKE 'QUICKSTART_PGCDC_ACCESS';
DESC EVENT TABLE OPENFLOW.OPENFLOW.EVENTS;
```

---

## STEP 3: Create Deployment (Snowsight UI) - 10 minutes

**Manual steps in Snowsight:**

1. Open browser: https://app.snowflake.com/
2. Switch role to **OPENFLOW_ADMIN** (top-right)
3. Navigate: **Data** → **Openflow** → **Launch Openflow**
4. Click **Deployments** tab
5. Click **"+ Create deployment"** button
6. Configuration:
   - Click **Next** on Prerequisites
   - Deploy to: **Snowflake** (NOT BYOC)
   - Deployment name: `SPCS_DEPLOYMENT_1`
   - Click **Create Deployment**
7. Wait for status: **Active** (~5-10 minutes)

✅ **Checkpoint:** Deployment shows "Active" status

---

## STEP 4: Link Event Table (SQL) - 1 minute

```sql
USE ROLE OPENFLOW_ADMIN;

-- Get deployment UUID
SHOW OPENFLOW DATA PLANE INTEGRATIONS;
```

**Copy the integration name** (e.g., `OPENFLOW_DATAPLANE_04C49FD7_C36C_48D9_AB43_D58FACCEE63E`)

**Then run** (replace with your UUID):

```sql
ALTER OPENFLOW DATA PLANE INTEGRATION OPENFLOW_DATAPLANE_<YOUR_UUID>
SET EVENT_TABLE = 'OPENFLOW.OPENFLOW.EVENTS';
```

✅ **Checkpoint:** No errors when running ALTER command

---

## STEP 5: Create Runtime Role (SQL) - 3 minutes

```sql
USE ROLE OPENFLOW_ADMIN;

-- Create runtime role
CREATE ROLE IF NOT EXISTS OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 TO ROLE OPENFLOW_ADMIN;
GRANT ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 TO USER IDENTIFIER(CURRENT_USER());

-- Grant basic permissions
USE ROLE ACCOUNTADMIN;
GRANT USAGE ON DATABASE OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT USAGE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT CREATE SCHEMA ON DATABASE OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT CREATE TABLE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT CREATE VIEW ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT CREATE STAGE ON SCHEMA OPENFLOW.OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT USAGE, OPERATE ON WAREHOUSE OPENFLOW_WH TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT INSERT ON EVENT TABLE OPENFLOW.OPENFLOW.EVENTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT SELECT ON EVENT TABLE OPENFLOW.OPENFLOW.EVENTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
GRANT USAGE ON INTEGRATION QUICKSTART_PGCDC_ACCESS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;

-- CRITICAL: Grant OWNERSHIP (required for CDC)
GRANT OWNERSHIP ON DATABASE OPENFLOW TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 COPY CURRENT GRANTS;

-- Grant MANAGE GRANTS
GRANT MANAGE GRANTS ON ACCOUNT TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
```

✅ **Checkpoint:** Verify by running:
```sql
SHOW GRANTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
```
Look for: `OWNERSHIP` on `DATABASE OPENFLOW`

---

## STEP 6: Log Out & Log Back In (Snowsight) - 1 minute

**Required for default role change to take effect:**

1. Click your profile (top-right)
2. Click **Log out**
3. Log back in with your credentials
4. Verify role shows **OPENFLOW_ADMIN** (top-right)

✅ **Checkpoint:** Default role is now OPENFLOW_ADMIN

---

## STEP 7: Create Runtime (Snowsight UI) - 10 minutes

**Manual steps in Snowsight:**

1. Navigate: **Data** → **Openflow** → **Launch Openflow**
2. Click **Runtimes** tab
3. Click **"+ Create Runtime"** button
4. Configuration:
   - Select Deployment: `SPCS_DEPLOYMENT_1`
   - Runtime Name: `SPCS_DEPLOYMENT_1_RUNTIME1`
   - Node Type: **MEDIUM**
   - Min Nodes: **1**
   - Max Nodes: **3**
   - Runtime Role: `OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1`
   - External Access Integrations: Check `QUICKSTART_PGCDC_ACCESS`
5. Click **Create**
6. Wait for status: **Active** (~5-10 minutes)

✅ **Checkpoint:** Runtime shows "Active" status

---

## STEP 8: Add PostgreSQL Connector (Openflow UI) - 5 minutes

**In Openflow UI:**

1. Click on your runtime: `SPCS_DEPLOYMENT_1_RUNTIME1`
2. Click **"Add Connector"** or **"+ Connector"**
3. Select **"PostgreSQL CDC"**
4. Fill in the form:

### PostgreSQL Connection Settings

```
PostgreSQL Connection URL:
jdbc:postgresql://<YOUR-POSTGRES-HOST>:5432/<YOUR-DATABASE>

PostgreSQL JDBC Driver:
postgresql-42.7.7.jar

PostgreSQL Username:
<YOUR-USERNAME>

PostgreSQL Password:
<YOUR-PASSWORD>

Publication Name:
<YOUR-PUBLICATION-NAME>

Replication Slot Name:
(leave empty)
```

### Snowflake Destination Settings

```
Destination Database:
OPENFLOW

Snowflake Authentication Strategy:
SNOWFLAKE_SESSION_TOKEN

Snowflake Role:
OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1

Snowflake Username:
(leave empty)

Snowflake Warehouse:
OPENFLOW_WH
```

5. Click **Test Connection**
6. **CRITICAL:** Before starting, find and **enable all Controller Services**:
   - Look for "Controller Services" section in connector config
   - Click ⚡ or "Enable" for each service
7. Click **Save**
8. Click **Start**

✅ **Checkpoint:** Connector shows "Starting" status, no immediate errors

---

## STEP 9: Grant CDC Schema Ownership (SQL) - 2 minutes

**Wait 1-2 minutes for connector to create the schema, then:**

```sql
USE ROLE ACCOUNTADMIN;

-- Check what schema was created
USE DATABASE OPENFLOW;
SHOW SCHEMAS;
```

**Look for a new schema** (e.g., `healthcare`, `public`, or your PostgreSQL schema name)

**Then grant ownership** (replace `healthcare` with your actual schema):

```sql
GRANT OWNERSHIP ON SCHEMA OPENFLOW."healthcare" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 
  COPY CURRENT GRANTS;

GRANT OWNERSHIP ON ALL TABLES IN SCHEMA OPENFLOW."healthcare" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 
  COPY CURRENT GRANTS;

GRANT ALL PRIVILEGES ON FUTURE TABLES IN SCHEMA OPENFLOW."healthcare" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
```

✅ **Checkpoint:** No errors when running GRANT commands

---

## STEP 10: Restart Connector (Openflow UI) - 2 minutes

**In Openflow UI:**

1. Click on your connector
2. Click **Stop**
3. Wait for it to fully stop
4. Click **Start**
5. Monitor for status changes

✅ **Checkpoint:** Connector shows "Running" status

---

## STEP 11: Verify Data Flow (SQL) - 5 minutes

**Wait 2-3 minutes for initial snapshot, then verify:**

```sql
USE ROLE OPENFLOW_ADMIN;
USE DATABASE OPENFLOW;

-- Check schemas
SHOW SCHEMAS;

-- Check tables (replace 'healthcare' with your schema)
SHOW TABLES IN SCHEMA OPENFLOW."healthcare";

-- Check row counts
SELECT 
    table_name,
    row_count
FROM OPENFLOW.INFORMATION_SCHEMA.TABLES 
WHERE table_schema = 'healthcare'
ORDER BY table_name;

-- Sample data
SELECT * FROM OPENFLOW."healthcare".<YOUR_TABLE_NAME> LIMIT 10;
```

✅ **Checkpoint:** Tables exist and have data (row_count > 0)

---

## Troubleshooting

### If you see: "Authorization failed after retry"

**Cause:** Missing OWNERSHIP permission

**Fix:**
```sql
USE ROLE ACCOUNTADMIN;
GRANT OWNERSHIP ON SCHEMA OPENFLOW."<your-schema>" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 
  COPY CURRENT GRANTS;
```
Then restart connector.

---

### If you see: "Controller Service is disabled"

**Cause:** Controller services not enabled

**Fix:**
1. Stop connector
2. In connector config, find "Controller Services"
3. Enable all services (click ⚡)
4. Save and start connector

---

### If tables created but no data (row_count = 0)

**Causes:** Usually a combination of the above issues

**Fix:**
1. Grant OWNERSHIP (see above)
2. Enable controller services (see above)
3. Restart connector
4. Wait 2-3 minutes
5. Re-check row counts

---

### Check Connector Logs

```sql
SELECT 
    TIMESTAMP,
    RECORD_TYPE,
    RECORD
FROM OPENFLOW.OPENFLOW.EVENTS
ORDER BY TIMESTAMP DESC
LIMIT 50;
```

---

## Success Criteria

You should have:

- ✅ Deployment in "Active" state
- ✅ Runtime in "Active" state
- ✅ Connector in "Running" state
- ✅ Tables created in `OPENFLOW.<schema>` schema
- ✅ Data flowing (row_count > 0)
- ✅ CDC changes being captured in real-time

---

## Quick Reference

### Your Object Names

| Object Type | Name |
|-------------|------|
| Admin Role | `OPENFLOW_ADMIN` |
| Database | `OPENFLOW` |
| Warehouse | `OPENFLOW_WH` |
| Event Table | `OPENFLOW.OPENFLOW.EVENTS` |
| Runtime Role | `OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1` |
| Integration | `QUICKSTART_PGCDC_ACCESS` |
| Deployment | `SPCS_DEPLOYMENT_1` |
| Runtime | `SPCS_DEPLOYMENT_1_RUNTIME1` |

### Key SQL Commands

**Check data:**
```sql
SELECT table_name, row_count 
FROM OPENFLOW.INFORMATION_SCHEMA.TABLES 
WHERE table_schema = '<your-schema>';
```

**Check permissions:**
```sql
SHOW GRANTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
```

**Check logs:**
```sql
SELECT * FROM OPENFLOW.OPENFLOW.EVENTS ORDER BY TIMESTAMP DESC LIMIT 20;
```

---

## Total Time: ~45 minutes

- SQL Setup: ~15 minutes
- Deployment Creation: ~10 minutes
- Runtime Creation: ~10 minutes
- Connector Setup: ~10 minutes

---

**Setup Complete!** Your PostgreSQL CDC data should now be flowing into Snowflake. 🚀

For detailed troubleshooting and explanations, see: `OPENFLOW_SPCS_SETUP_README.md`

