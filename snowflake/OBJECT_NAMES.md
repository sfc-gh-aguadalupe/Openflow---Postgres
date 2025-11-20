# Snowflake Object Names Reference

This guide uses the following object names (different from the original quickstart guide).

## Object Mapping

| Object Type | Name Used in This Repo |
|-------------|------------------------|
| **Admin Role** | `OPENFLOW_ADMIN` |
| **Runtime Role** | `OPENFLOWRUNTIMEROLE_SPCS_DEPLOYMENT_1_RUNTIME1` |
| **Database** | `OPENFLOW` |
| **Warehouse** | `OPENFLOW_WH` |
| **Event Table** | `OPENFLOW.OPENFLOW.EVENTS` |
| **CDC Schema** | `OPENFLOW."healthcare"` |
| **Network Schema** | `OPENFLOW.NETWORKS` |
| **External Access Integration** | `QUICKSTART_PGCDC_ACCESS` |
| **Deployment Name** | `SPCS_DEPLOYMENT_1` |
| **Runtime Name** | `SPCS_DEPLOYMENT_1_RUNTIME1` |

## Why Different from Original Guide?

The original PostgreSQL CDC guide uses:
- `QUICKSTART_ROLE`
- `QUICKSTART_PGCDC_DB`
- `QUICKSTART_PGCDC_WH`

We combined the **Openflow SPCS setup** with the **PostgreSQL CDC setup**, using objects from the SPCS guide (`OPENFLOW`, `OPENFLOW_ADMIN`, etc.) while keeping the integration name (`QUICKSTART_PGCDC_ACCESS`) from the PostgreSQL guide.

## All SQL Scripts Updated

All SQL scripts in this folder use the correct object names listed above:
- ✅ `setup_script.sql` - Complete setup with correct objects
- ✅ `verify_snapshot.sql` - Uses `OPENFLOW`, `OPENFLOW_ADMIN`, `OPENFLOW_WH`
- ✅ `analytics_queries.sql` - Uses `OPENFLOW`, `OPENFLOW_ADMIN`, `OPENFLOW_WH`
- ℹ️ `snowflake_setup.sql` - Original guide (kept as reference, uses old names)

## Quick Start Commands

```sql
-- Connect with correct role and context
USE ROLE OPENFLOW_ADMIN;
USE DATABASE OPENFLOW;
USE SCHEMA "healthcare";
USE WAREHOUSE OPENFLOW_WH;

-- Check your objects
SHOW ROLES LIKE 'OPENFLOW%';
SHOW DATABASES LIKE 'OPENFLOW';
SHOW WAREHOUSES LIKE 'OPENFLOW_WH';
SHOW INTEGRATIONS LIKE 'QUICKSTART_PGCDC_ACCESS';
```

