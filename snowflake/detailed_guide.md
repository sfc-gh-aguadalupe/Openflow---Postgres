# Openflow SPCS PostgreSQL CDC - Complete Setup Guide

This guide documents the complete setup process for **Snowflake Openflow SPCS** with **PostgreSQL CDC**, including all troubleshooting steps and lessons learned.

## 📋 Table of Contents

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Setup Process](#setup-process)
- [Critical Permissions](#critical-permissions)
- [Connector Configuration](#connector-configuration)
- [Troubleshooting](#troubleshooting)
- [Verification](#verification)
- [Key Learnings](#key-learnings)

---

## Overview

This setup combines two Snowflake guides:
1. **[Openflow SPCS Quickstart](https://www.snowflake.com/en/developers/guides/getting-started-with-openflow-spcs/)** - Core Openflow setup
2. **[PostgreSQL CDC Quickstart](getting-started-with-openflow-postgresql-cdc.md)** - PostgreSQL-specific configuration

### Architecture

```
PostgreSQL (AWS RDS) ──> Openflow Runtime ──> Snowflake Database
        ↓                      ↓                      ↓
  CDC Publication      Snowpipe Streaming      Healthcare Tables
```

---

## Prerequisites

### 1. Snowflake Account
- ✅ Production account (not trial)
- ✅ ACCOUNTADMIN or equivalent role
- ✅ Account in AWS or Azure Commercial Regions
- ✅ BCR Bundle 2025_06 enabled

### 2. PostgreSQL Database
- ✅ PostgreSQL 12+ (tested with PostgreSQL 17)
- ✅ Cloud-hosted (AWS RDS, GCP Cloud SQL, Azure Database)
- ✅ Logical replication enabled (`wal_level = logical`)
- ✅ Network accessible from Snowflake
- ✅ CDC publication created

### 3. Tools
- Snowflake CLI (`snow`) - for SQL execution
- Access to Snowsight UI - for deployment/runtime creation
- PostgreSQL client (`psql`) - for database validation

---

## Setup Process

### Phase 1: Core Openflow SPCS Setup (SQL)

Execute: `OPENFLOW_SPCS_SETUP_SCRIPT.sql` (Parts 1-2)

**Key Objects Created:**
- `OPENFLOW_ADMIN` role - Admin role for Openflow management
- `OPENFLOW` database - Container for all CDC data
- `OPENFLOW.OPENFLOW` schema - For event tables and metadata
- `OPENFLOW_WH` warehouse - Compute for data processing
- `OPENFLOW.OPENFLOW.EVENTS` event table - For logging and monitoring
- `QUICKSTART_PGCDC_ACCESS` integration - Network access to PostgreSQL

**Duration:** ~5 minutes

---

### Phase 2: Create Deployment (UI)

**Manual Step in Snowsight:**

1. Navigate to **Data → Openflow → Launch Openflow**
2. Go to **Deployments** tab
3. Click **"+ Create deployment"**
4. Configure:
   - Deployment name: `SPCS_DEPLOYMENT_1`
   - Deploy to: **Snowflake** (not BYOC)
5. Wait for **Active** status (~5-10 minutes)

After deployment is active:

```sql
-- Link event table to deployment
SHOW OPENFLOW DATA PLANE INTEGRATIONS;
-- Copy the integration name

ALTER OPENFLOW DATA PLANE INTEGRATION OPENFLOW_DATAPLANE_<UUID>
SET EVENT_TABLE = 'OPENFLOW.OPENFLOW.EVENTS';
```

**Duration:** ~10 minutes

---

### Phase 3: Create Runtime Role (SQL)

Execute: `OPENFLOW_SPCS_SETUP_SCRIPT.sql` (Part 5)

**Critical Permissions:**
```sql
-- Most important: OWNERSHIP (required for Snowpipe Streaming)
GRANT OWNERSHIP ON DATABASE OPENFLOW TO ROLE <RUNTIME_ROLE> COPY CURRENT GRANTS;

-- Also required
GRANT MANAGE GRANTS ON ACCOUNT TO ROLE <RUNTIME_ROLE>;
GRANT USAGE ON INTEGRATION QUICKSTART_PGCDC_ACCESS TO ROLE <RUNTIME_ROLE>;
```

**Duration:** ~2 minutes

---

### Phase 4: Create Runtime (UI)

**Manual Step in Snowsight:**

1. Navigate to **Data → Openflow → Launch Openflow**
2. Go to **Runtimes** tab
3. Click **"+ Create Runtime"**
4. Configure:
   - Select Deployment: `SPCS_DEPLOYMENT_1`
   - Runtime Name: `SPCS_DEPLOYMENT_1_RUNTIME1`
   - Node Type: **MEDIUM**
   - Min/Max Nodes: **1-3**
   - Runtime Role: `OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1`
   - External Access Integrations: `QUICKSTART_PGCDC_ACCESS`
5. Wait for **Active** status (~5-10 minutes)

**Duration:** ~10 minutes

---

### Phase 5: Add PostgreSQL Connector (UI)

**Manual Step in Openflow UI:**

1. Click on your runtime: `SPCS_DEPLOYMENT_1_RUNTIME1`
2. Click **"Add Connector"** or **"+ Connector"**
3. Select **"PostgreSQL CDC"**
4. Configure:

#### Connection Settings
```
PostgreSQL Connection URL:
  jdbc:postgresql://<your-postgres-host>:5432/postgres

PostgreSQL JDBC Driver:
  postgresql-42.7.7.jar

PostgreSQL Username:
  postgres

PostgreSQL Password:
  <your-password>

Publication Name:
  healthcare_cdc_publication

Replication Slot Name:
  (leave empty for auto-generation)
```

#### Snowflake Destination Settings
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

5. Test Connection
6. **Enable all Controller Services** (critical!)
7. Save and Start connector

**Duration:** ~5 minutes

---

### Phase 6: Grant CDC Schema Ownership (SQL)

**After connector creates schema but before data flows:**

```sql
USE ROLE ACCOUNTADMIN;

-- Grant ownership of the CDC schema
GRANT OWNERSHIP ON SCHEMA OPENFLOW."healthcare" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 
  COPY CURRENT GRANTS;

-- Grant ownership of all tables
GRANT OWNERSHIP ON ALL TABLES IN SCHEMA OPENFLOW."healthcare" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 
  COPY CURRENT GRANTS;

-- Grant future table permissions
GRANT ALL PRIVILEGES ON FUTURE TABLES IN SCHEMA OPENFLOW."healthcare" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
```

Then **restart the connector** in Openflow UI.

**Duration:** ~2 minutes

---

## Critical Permissions

### Why OWNERSHIP is Required

The PostgreSQL CDC guide (`1.snowflake_setup.sql`) explicitly grants **OWNERSHIP** of the database and schema to the runtime role:

```sql
-- From 1.snowflake_setup.sql lines 32-33 (original guide)
GRANT OWNERSHIP ON DATABASE QUICKSTART_PGCDC_DB TO ROLE QUICKSTART_ROLE;
GRANT OWNERSHIP ON SCHEMA QUICKSTART_PGCDC_DB.PUBLIC TO ROLE QUICKSTART_ROLE;
```

**In our actual setup, we used:**

```sql
-- What we actually executed
GRANT OWNERSHIP ON DATABASE OPENFLOW 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 
  COPY CURRENT GRANTS;

GRANT OWNERSHIP ON SCHEMA OPENFLOW."healthcare" 
  TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1 
  COPY CURRENT GRANTS;
```

**This is CRITICAL for Snowpipe Streaming (CDC) to work.**

Without OWNERSHIP, you'll get authorization errors:
```
java.lang.SecurityException: Authorization failed after retry
```

### Permission Hierarchy

1. **Account Level:**
   - `MANAGE GRANTS` - Allows self-management of permissions
   
2. **Database Level:**
   - `OWNERSHIP` - Full control over database
   - `CREATE SCHEMA` - Create new schemas for CDC data

3. **Schema Level:**
   - `OWNERSHIP` - Full control over schema (required for Snowpipe Streaming)
   - `CREATE TABLE`, `CREATE VIEW`, `CREATE STAGE` - Object creation

4. **Integration Level:**
   - `USAGE` on External Access Integration - Network access to PostgreSQL

---

## Connector Configuration

### PostgreSQL Connection String Format

```
jdbc:postgresql://<hostname>:<port>/<database>
```

**Examples:**
- AWS RDS: `jdbc:postgresql://mydb.abc123.us-east-1.rds.amazonaws.com:5432/postgres`
- GCP Cloud SQL: `jdbc:postgresql://34.123.45.67:5432/postgres`
- Azure Database: `jdbc:postgresql://myserver.postgres.database.azure.com:5432/postgres`

### Password Handling

For passwords with special characters, Openflow handles them correctly. No escaping needed in the UI form.

### Publication Requirements

Your PostgreSQL database must have a CDC publication created:

```sql
-- Example from 0.init_healthcare.sql
CREATE PUBLICATION healthcare_cdc_publication FOR ALL TABLES;
```

---

## Troubleshooting

### Issue 1: "Authorization failed after retry"

**Symptom:**
```
java.lang.SecurityException: Authorization failed after retry
```

**Cause:** Runtime role doesn't have OWNERSHIP of database/schema.

**Solution:**
```sql
USE ROLE ACCOUNTADMIN;
GRANT OWNERSHIP ON DATABASE OPENFLOW TO ROLE <RUNTIME_ROLE> COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA OPENFLOW."<schema>" TO ROLE <RUNTIME_ROLE> COPY CURRENT GRANTS;
```

Then restart the connector.

---

### Issue 2: "Cannot access runtime with MFA authentication"

**Symptom:** Can't log into runtime in Openflow UI.

**Cause:** User's default role is set to `ACCOUNTADMIN`.

**Solution:**
```sql
ALTER USER <username> SET DEFAULT_ROLE = 'OPENFLOW_ADMIN';
```

Then log out and log back into Snowsight.

---

### Issue 3: "Controller Services are disabled"

**Symptom:**
```
Controller Service with ID xxx is disabled
```

**Cause:** Controller services (connection pools) aren't enabled.

**Solution:**
1. In connector configuration, find **Controller Services** section
2. Enable all services (click ⚡ or enable button)
3. Save and start connector

---

### Issue 4: Tables created but no data

**Symptom:** Tables appear in `OPENFLOW.healthcare` schema with 0 rows.

**Cause:** Usually a combination of:
1. Missing OWNERSHIP permission
2. Disabled controller services
3. Network connectivity issues

**Solution:**
1. Grant OWNERSHIP (see Issue 1)
2. Enable controller services (see Issue 3)
3. Check event table for errors:
```sql
SELECT * FROM OPENFLOW.OPENFLOW.EVENTS 
ORDER BY TIMESTAMP DESC 
LIMIT 100;
```

---

### Issue 5: Network connectivity errors

**Symptom:** Connector can't reach PostgreSQL.

**Cause:** Security group or firewall blocking Snowflake.

**Solution:**
1. **AWS RDS:** Add Snowflake IPs to security group inbound rules
2. **GCP/Azure:** Update firewall rules
3. Verify with:
```sql
-- Check network rule
DESC NETWORK RULE OPENFLOW.NETWORKS.postgres_network_rule;

-- Check external access integration
DESC INTEGRATION QUICKSTART_PGCDC_ACCESS;
```

---

## Verification

### Check Deployment Status

```sql
SHOW OPENFLOW DATA PLANE INTEGRATIONS;
```

### Check Runtime Role Permissions

```sql
SHOW GRANTS TO ROLE OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1;
```

Look for:
- ✅ `OWNERSHIP` on `DATABASE OPENFLOW`
- ✅ `OWNERSHIP` on `SCHEMA OPENFLOW."healthcare"`
- ✅ `MANAGE GRANTS` on `ACCOUNT`
- ✅ `USAGE` on `INTEGRATION QUICKSTART_PGCDC_ACCESS`

### Check CDC Data

```sql
-- Check schemas
USE DATABASE OPENFLOW;
SHOW SCHEMAS;

-- Check tables and row counts
SELECT 
    table_schema, 
    table_name,
    row_count,
    bytes
FROM OPENFLOW.INFORMATION_SCHEMA.TABLES 
WHERE table_schema = 'healthcare'
ORDER BY table_name;

-- Sample data
SELECT * FROM OPENFLOW."healthcare".patients LIMIT 10;
SELECT * FROM OPENFLOW."healthcare".appointments LIMIT 10;
```

### Check Connector Events

```sql
SELECT 
    TIMESTAMP,
    RECORD_TYPE,
    RECORD
FROM OPENFLOW.OPENFLOW.EVENTS
ORDER BY TIMESTAMP DESC
LIMIT 20;
```

---

## Key Learnings

### 1. Openflow SPCS vs. Other Openflow Deployments

This guide focuses on **Openflow SPCS** (Snowpark Container Services), not:
- Openflow on AWS BYOC (Bring Your Own Compute)
- Openflow on other cloud providers

The setup is significantly different for BYOC deployments.

---

### 2. Two Critical Manual Steps

The following **cannot** be automated via SQL and **must** be done in Snowsight UI:

1. **Create Deployment** - Creates the Openflow control plane
2. **Create Runtime** - Creates compute environment for connectors

---

### 3. OWNERSHIP is the Key Permission

The most common issue is missing OWNERSHIP permission. The guide (`1.snowflake_setup.sql`) explicitly shows this:

```sql
GRANT OWNERSHIP ON DATABASE ... TO ROLE ...;
```

This is **not the same** as:
```sql
GRANT ALL PRIVILEGES ON DATABASE ... TO ROLE ...;
```

OWNERSHIP is required for Snowpipe Streaming (CDC) to work.

---

### 4. Default Role Matters

Openflow requires users to have a non-`ACCOUNTADMIN` default role. Set it to `OPENFLOW_ADMIN`:

```sql
ALTER USER <username> SET DEFAULT_ROLE = 'OPENFLOW_ADMIN';
```

---

### 5. Controller Services Must Be Enabled

When creating a connector, the controller services (connection pools, state services) are created but **not enabled** by default. You must enable them manually before starting the connector.

---

### 6. Schema Naming

The connector creates a schema with the same name as the PostgreSQL schema (e.g., `healthcare`). Snowflake treats this as lowercase `"healthcare"` (with quotes).

When querying:
```sql
-- Correct
SELECT * FROM OPENFLOW."healthcare".patients;

-- Also works (Snowflake normalizes)
SELECT * FROM OPENFLOW.healthcare.patients;
```

---

### 7. Restart After Permission Changes

After granting permissions (especially OWNERSHIP), always **restart the connector** for changes to take effect.

---

## Object Naming Summary

### What We Created (Different from Guide)

| Guide Object | Our Object |
|--------------|------------|
| `QUICKSTART_ROLE` | `OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1` |
| `QUICKSTART_PGCDC_DB` | `OPENFLOW` |
| `QUICKSTART_PGCDC_WH` | `OPENFLOW_WH` |
| `QUICKSTART_PGCDC_DB.NETWORKS` | `OPENFLOW.NETWORKS` |

### Why Different?

We combined:
1. **SPCS Openflow setup** (from `sfguide-getting-started-with-openflow-spcs`)
2. **PostgreSQL CDC setup** (from `sfguide-getting-started-openflow-postgresql-cdc`)

The SPCS guide creates `OPENFLOW_ADMIN`, `OPENFLOW` database, etc.
The PostgreSQL guide expects `QUICKSTART_ROLE`, `QUICKSTART_PGCDC_DB`, etc.

Both approaches work, but object names must be consistent throughout your setup.

---

## Total Setup Time

- **SQL Execution:** ~10 minutes
- **Deployment Creation:** ~10 minutes
- **Runtime Creation:** ~10 minutes
- **Connector Configuration:** ~5 minutes
- **Initial Data Snapshot:** ~5-10 minutes

**Total:** ~40-45 minutes

---

## References

1. [Getting Started with Openflow SPCS](https://www.snowflake.com/en/developers/guides/getting-started-with-openflow-spcs/)
2. [PostgreSQL CDC Quickstart](getting-started-with-openflow-postgresql-cdc.md)
3. [Snowflake Openflow Documentation](https://docs.snowflake.com/en/user-guide/data-integration/openflow/)
4. [Snowpipe Streaming](https://docs.snowflake.com/en/user-guide/data-load-snowpipe-streaming)

---

## Support

For issues or questions:
- Check `OPENFLOW.OPENFLOW.EVENTS` table for connector logs
- Review Snowflake Openflow documentation
- Contact Snowflake Support with account details and error logs

---

**Last Updated:** November 18, 2025  
**Tested With:**
- Snowflake Account: AWS US-East-2
- PostgreSQL: 17 (AWS RDS)
- Openflow SPCS: Public Preview (Sept 2025)

