# PostgreSQL CDC Testing & Validation Guide

This document provides instructions for testing and validating an **existing** AWS RDS PostgreSQL instance for Change Data Capture (CDC) with Snowflake Openflow.

> **Assumption:** You already have an AWS RDS PostgreSQL instance with logical replication enabled. This guide focuses on client setup, connection testing, and CDC validation.

---

## Table of Contents

1. [Prerequisites](#1-prerequisites)
2. [Install PostgreSQL Client](#2-install-postgresql-client)
3. [Password Handling (IMPORTANT)](#3-password-handling-important)
4. [Test Connection](#4-test-connection)
5. [Verify Logical Replication](#5-verify-logical-replication)
6. [Grant Replication Privileges](#6-grant-replication-privileges)
7. [Initialize Healthcare Database](#7-initialize-healthcare-database)
8. [Verify CDC Configuration](#8-verify-cdc-configuration)
9. [Connection Details Summary](#9-connection-details-summary)
10. [Troubleshooting](#10-troubleshooting)
11. [Quick Reference Commands](#11-quick-reference-commands)

---

## 1. Prerequisites

Before starting, ensure you have:

- ✅ **AWS RDS PostgreSQL instance** (v11-17) running and accessible
- ✅ **Logical replication enabled** (`wal_level = logical`, `rds.logical_replication = 1`)
- ✅ **Public accessibility enabled** (or VPC peering configured)
- ✅ **Security group** allows inbound traffic on port 5432
- ✅ **Connection details**:
  - Endpoint (e.g., `your-db.region.rds.amazonaws.com`)
  - Port (typically `5432`)
  - Master username (typically `postgres`)
  - Master password

> **Quick Check:** Can you see your RDS instance in "Available" status in the AWS RDS Console?

---

## 2. Install PostgreSQL Client

Install `psql` command-line client to connect to PostgreSQL.

### macOS (using Homebrew)

```bash
# Install PostgreSQL 17 client (or match your RDS version)
brew install postgresql@17

# Add to PATH (for current session)
export PATH="/usr/local/opt/postgresql@17/bin:$PATH"

# Add to PATH permanently (recommended)
echo 'export PATH="/usr/local/opt/postgresql@17/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc

# Verify installation
psql --version
```

**Expected output:**
```
psql (PostgreSQL) 17.7 (Homebrew)
```

### Ubuntu/Debian

```bash
sudo apt-get update
sudo apt-get install postgresql-client
psql --version
```

### RHEL/CentOS

```bash
sudo yum install postgresql
psql --version
```

### Windows

Download from [PostgreSQL Downloads](https://www.postgresql.org/download/windows/)

---

## 3. Password Handling (IMPORTANT)

> ⚠️ **CRITICAL:** PostgreSQL passwords containing special characters require careful handling, especially if they contain backslashes (`\`), quotes (`'` or `"`), or other shell metacharacters.

### The Problem We Encountered

When testing this setup, we encountered authentication failures with a password containing special characters: `4?tr5~R1BB\j`

**Two methods were tested:**

#### ❌ Method 1: `.pgpass` File (FAILED)

The traditional `.pgpass` file approach failed due to improper backslash escaping:

```bash
# This FAILED with authentication errors
echo "host:5432:postgres:postgres:4?tr5~R1BB\j" >> ~/.pgpass
chmod 0600 ~/.pgpass
psql -h host -p 5432 -U postgres -d postgres
```

**Error encountered:**
```
FATAL: password authentication failed for user "postgres"
password retrieved from file "/Users/user/.pgpass"
```

The backslash in the password needed different escaping rules, and getting this right in `.pgpass` is error-prone.

#### ✅ Method 2: PGPASSWORD Environment Variable (SUCCESS)

Using the `PGPASSWORD` environment variable worked immediately:

```bash
PGPASSWORD='4?tr5~R1BB\j' psql -h host -p 5432 -U postgres -d postgres
```

This worked because the single quotes preserve the password exactly as-is, without any shell interpretation.

### Recommended Approach

**For passwords with special characters, always use `PGPASSWORD`:**

```bash
# General format
PGPASSWORD='your-password-with-special-chars' psql -h endpoint -p 5432 -U postgres -d postgres

# Example with special characters
PGPASSWORD='P@ssw0rd!#$%\special' psql -h your-endpoint -U postgres -d postgres
```

**Why this works:**
- Single quotes (`'`) prevent shell interpretation
- No escaping needed inside single quotes
- Works with backslashes, quotes, spaces, and other special characters
- More reliable than `.pgpass` for complex passwords

### Alternative: Use a Password File with Proper Escaping

If you must use `.pgpass`, escape special characters carefully:

```bash
# For backslashes, you may need to double-escape
echo "host:5432:postgres:postgres:4?tr5~R1BB\\\\j" >> ~/.pgpass
chmod 0600 ~/.pgpass
```

However, this is **error-prone** and **not recommended** for passwords with special characters.

### Key Takeaway

**🎯 Best Practice: Use `PGPASSWORD='password'` for any password containing special characters.**

All commands in this guide use the `PGPASSWORD` method for reliability.

---

## 4. Test Connection

### Get Your RDS Connection Details

1. **AWS Console** → **RDS** → **Databases** → Select your instance
2. **Connectivity & security** tab
3. Note these values:
   - **Endpoint**: `your-db.xxxx.region.rds.amazonaws.com`
   - **Port**: `5432`
   - **Master username**: `postgres` (or your username)
   - **Master password**: (from your records)

### Test Basic Connection

```bash
# Set PATH (if not permanent)
export PATH="/usr/local/opt/postgresql@17/bin:$PATH"

# Test connection - replace with your actual endpoint and password
PGPASSWORD='your-password' psql \
  -h your-db.xxxx.region.rds.amazonaws.com \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT version();"
```

**Expected output:**
```
                                      version                                       
------------------------------------------------------------------------------------
 PostgreSQL 17.6 on aarch64-unknown-linux-gnu, compiled by gcc (GCC) 12.4.0, 64-bit
(1 row)
```

✅ **Success!** Your PostgreSQL instance is accessible.

### Verify Current Database and User

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT current_database(), current_user;"
```

**Expected output:**
```
 current_database | current_user 
------------------+--------------
 postgres         | postgres
(1 row)
```

---

## 5. Verify Logical Replication

### Check wal_level Setting

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SHOW wal_level;"
```

**Expected output:**
```
 wal_level 
-----------
 logical
(1 row)
```

✅ **Must be `logical`** for CDC to work.

❌ If you see `replica` or `minimal`, logical replication is NOT enabled. You'll need to:
1. Create a custom parameter group with `rds.logical_replication = 1`
2. Apply it to your RDS instance
3. Reboot the instance

### Check RDS Logical Replication Setting

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SHOW rds.logical_replication;"
```

**Expected output:**
```
 rds.logical_replication 
-------------------------
 on
(1 row)
```

✅ **Must be `on`** for AWS RDS CDC.

---

## 6. Grant Replication Privileges

### Check Current Privileges

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT r.rolname, r.rolsuper, r.rolreplication, 
      ARRAY(SELECT b.rolname 
            FROM pg_catalog.pg_auth_members m 
            JOIN pg_catalog.pg_roles b ON (m.roleid = b.oid) 
            WHERE m.member = r.oid) as memberof 
      FROM pg_roles r 
      WHERE r.rolname = 'postgres';"
```

**Expected output (BEFORE granting):**
```
 rolname  | rolsuper | rolreplication |    memberof       
----------+----------+----------------+-------------------
 postgres | f        | f              | {rds_superuser}
```

### Grant AWS RDS Replication Role

AWS RDS uses the `rds_replication` role instead of direct REPLICATION attribute:

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "GRANT rds_replication TO postgres;"
```

**Expected output:**
```
GRANT ROLE
```

### Verify Replication Privileges (After Grant)

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT r.rolname, r.rolsuper, r.rolreplication, 
      ARRAY(SELECT b.rolname 
            FROM pg_catalog.pg_auth_members m 
            JOIN pg_catalog.pg_roles b ON (m.roleid = b.oid) 
            WHERE m.member = r.oid) as memberof 
      FROM pg_roles r 
      WHERE r.rolname = 'postgres';"
```

**Expected output (AFTER granting):**
```
 rolname  | rolsuper | rolreplication |            memberof             
----------+----------+----------------+---------------------------------
 postgres | f        | f              | {rds_superuser,rds_replication}
```

✅ The `memberof` column must include `rds_replication`

---

## 7. Initialize Healthcare Database

### Run Initialization Script

Navigate to the quickstart repository and run the healthcare database initialization script:

```bash
cd /path/to/sfguide-getting-started-openflow-postgresql-cdc

PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -f sql/0.init_healthcare.sql
```

**What this script does:**
1. Creates `healthcare` schema
2. Creates 4 tables: `patients`, `doctors`, `appointments`, `visits`
3. Loads synthetic data:
   - 100 patients
   - 10 doctors
   - 170 appointments
   - ~100 visit records
4. Creates indexes for performance
5. Creates CDC publication: `healthcare_cdc_publication`

**Expected output includes:**
```
CREATE SCHEMA
CREATE TABLE
CREATE TABLE
CREATE TABLE
CREATE TABLE
CREATE INDEX
...
INSERT 0 10
INSERT 0 100
INSERT 0 150
...
CREATE PUBLICATION
```

⏱️ **Duration**: ~10-15 seconds

> **Note:** You may see one error at the beginning about "permission denied to alter role" - this is expected and can be safely ignored since we already granted the `rds_replication` role.

---

## 8. Verify CDC Configuration

Run these verification queries to ensure everything is configured correctly.

### 8.1 Check Tables Exist

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "\dt healthcare.*"
```

**Expected output:**
```
              List of relations
   Schema   |     Name     | Type  |  Owner   
------------+--------------+-------+----------
 healthcare | appointments | table | postgres
 healthcare | doctors      | table | postgres
 healthcare | patients     | table | postgres
 healthcare | visits       | table | postgres
(4 rows)
```

✅ All 4 tables created

### 8.2 Check Row Counts

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT 
        (SELECT COUNT(*) FROM healthcare.patients) as patients,
        (SELECT COUNT(*) FROM healthcare.doctors) as doctors,
        (SELECT COUNT(*) FROM healthcare.appointments) as appointments,
        (SELECT COUNT(*) FROM healthcare.visits) as visits;"
```

**Expected output:**
```
 patients | doctors | appointments | visits 
----------+---------+--------------+--------
      100 |      10 |          170 |     ~100
```

✅ Data loaded successfully

### 8.3 Verify CDC Publication

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT * FROM pg_publication WHERE pubname = 'healthcare_cdc_publication';"
```

**Expected output:**
```
  oid  |          pubname           | pubowner | puballtables | pubinsert | pubupdate | pubdelete | pubtruncate 
-------+----------------------------+----------+--------------+-----------+-----------+-----------+-------------
 xxxxx | healthcare_cdc_publication |    xxxxx | t            | t         | t         | t         | t
```

✅ CDC publication exists

### 8.4 Verify Published Tables

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT schemaname, tablename 
      FROM pg_publication_tables 
      WHERE pubname = 'healthcare_cdc_publication';"
```

**Expected output:**
```
 schemaname |  tablename   
------------+--------------
 healthcare | patients
 healthcare | appointments
 healthcare | doctors
 healthcare | visits
(4 rows)
```

✅ All 4 tables are tracked for CDC

### 8.5 Check Complete CDC Configuration

```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "SELECT
        current_setting('wal_level') AS wal_level,
        current_setting('max_replication_slots') AS max_replication_slots,
        current_setting('max_wal_senders') AS max_wal_senders,
        (SELECT count(*) FROM pg_publication) AS publication_count,
        (SELECT count(*) FROM pg_replication_slots) AS active_slots;"
```

**Expected output:**
```
 wal_level | max_replication_slots | max_wal_senders | publication_count | active_slots 
-----------+-----------------------+-----------------+-------------------+--------------
 logical   | 20                    | 35              |                 1 |            0
```

**Validation checklist:**
- ✅ `wal_level` = `logical`
- ✅ `max_replication_slots` ≥ 1 (typically 10-20)
- ✅ `max_wal_senders` ≥ 1 (typically 10-35)
- ✅ `publication_count` = 1 (our healthcare_cdc_publication)
- ✅ `active_slots` = 0 (will become 1 when Openflow connects)

---

## 9. Connection Details Summary

### PostgreSQL Connection Information

**Save these for Snowflake Openflow configuration:**

```
Endpoint: openflow-postgres-cdc-demo.crqgiuuqiedb.us-east-2.rds.amazonaws.com
Port: 5432
Database: postgres
Username: postgres
Password: 4?tr5~R1BB\j
Publication Name: healthcare_cdc_publication
```

### For Snowflake Network Rule

When you reach the Snowflake setup (Step 1.snowflake_setup.sql, line 538), use:

```sql
VALUE_LIST = ('openflow-postgres-cdc-demo.crqgiuuqiedb.us-east-2.rds.amazonaws.com:5432');
```

### For Openflow Connector Configuration

When configuring the PostgreSQL connector parameters:

- **PostgreSQL Connection URL**: `jdbc:postgresql://openflow-postgres-cdc-demo.crqgiuuqiedb.us-east-2.rds.amazonaws.com:5432/postgres`
- **PostgreSQL Username**: `postgres`
- **PostgreSQL Password**: `4?tr5~R1BB\j`
- **Publication Name**: `healthcare_cdc_publication`
- **Replication Slot Name**: Leave empty (auto-generated by Openflow)

---

## 10. Troubleshooting

### Issue: Password Authentication Failed

**Symptom:**
```
FATAL: password authentication failed for user "postgres"
```

**Common Causes & Solutions:**

1. **Special characters in password** (most common):
   ```bash
   # ✅ CORRECT: Use PGPASSWORD with single quotes
   PGPASSWORD='your-password-with-$pecial!chars' psql -h endpoint -U postgres -d postgres
   
   # ❌ WRONG: Double quotes allow shell interpretation
   PGPASSWORD="your-password"  # May fail with special chars
   
   # ❌ WRONG: No quotes with special characters
   PGPASSWORD=your-password    # Will definitely fail
   ```

2. **Incorrect password**: Double-check your password (copy-paste from secure location)

3. **Wrong username**: Verify you're using the correct master username

4. **`.pgpass` file issues**: If using `.pgpass`, ensure:
   - File permissions are `0600`: `chmod 0600 ~/.pgpass`
   - Format is correct: `hostname:port:database:username:password`
   - Special characters are properly escaped (or switch to `PGPASSWORD`)

### Issue: Connection Timeout

**Symptom:**
```
connection timed out
```

**Solution:**
1. Check security group allows your IP on port 5432
2. Verify "Public accessibility" is set to "Yes" in RDS (or VPC peering configured)
3. Check your network/firewall allows outbound connections on port 5432
4. Verify the endpoint is correct (copy from RDS console)

---

### Issue: wal_level Not Set to Logical

**Symptom:**
```
 wal_level 
-----------
 replica
```

**Solution:**
Your RDS instance doesn't have logical replication enabled. You need to:
1. Create a custom parameter group with `rds.logical_replication = 1`
2. Apply it to your RDS instance
3. Reboot the instance
4. Wait 2-3 minutes, then verify again

### Issue: No Replication Privileges

**Symptom:**
```
 memberof 
----------
 {rds_superuser}
```

**Solution:**
```bash
PGPASSWORD='your-password' psql \
  -h your-endpoint \
  -p 5432 \
  -U postgres \
  -d postgres \
  -c "GRANT rds_replication TO postgres;"
```

Then verify again - should show `{rds_superuser,rds_replication}`

### Issue: Publication Not Found

**Symptom:**
```
(0 rows)
```

**Solution:**
1. Re-run the initialization script: `sql/0.init_healthcare.sql`
2. Or create publication manually:
   ```sql
   CREATE PUBLICATION healthcare_cdc_publication FOR ALL TABLES IN SCHEMA healthcare;
   ```

### Issue: No pg_hba.conf Entry

**Symptom:**
```
FATAL: no pg_hba.conf entry for host "x.x.x.x", user "postgres", database "postgres", no encryption
```

**Solution:**
Your IP address is not allowed to connect. This usually means:
1. Security group doesn't allow your IP on port 5432
2. Add your IP to the security group inbound rules
3. Or temporarily allow all IPs (0.0.0.0/0) for demo purposes

**Fix in AWS Console:**
1. Go to RDS → Your instance → VPC security group
2. Edit inbound rules
3. For the PostgreSQL rule (port 5432), change Source to "My IP" or "Anywhere-IPv4"
4. Save rules and try again immediately

---

## ✅ Setup Complete!

Your PostgreSQL instance is now fully configured for CDC with:
- ✅ Logical replication enabled (`wal_level = logical`)
- ✅ Healthcare schema with synthetic data (100 patients, 10 doctors, 170 appointments, ~100 visits)
- ✅ CDC publication tracking all healthcare tables
- ✅ Replication privileges granted (`rds_replication` role)
- ✅ Connection validated using PGPASSWORD method

**Next Steps:**
1. **Setup Snowflake Environment** - Configure database, warehouse, and network rules
2. **Configure Openflow SPCS Runtime** - Create runtime with external access integration
3. **Add PostgreSQL Connector** - Use connection details from this guide

> 📝 **Important:** Save your connection details (endpoint, password, publication name) for Snowflake configuration!

---

## 11. Quick Reference Commands

All commands below use the `PGPASSWORD` method for password handling. Replace `your-endpoint` and `your-password` with your actual values.

### Check PostgreSQL Version
```bash
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SELECT version();"
```

### Check Logical Replication Status
```bash
# Check wal_level
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SHOW wal_level;"

# Check RDS logical replication setting
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SHOW rds.logical_replication;"
```

### Check Replication Privileges
```bash
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SELECT r.rolname, ARRAY(SELECT b.rolname FROM pg_catalog.pg_auth_members m JOIN pg_catalog.pg_roles b ON (m.roleid = b.oid) WHERE m.member = r.oid) as memberof FROM pg_roles r WHERE r.rolname = 'postgres';"
```

### List Publications
```bash
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SELECT pubname FROM pg_publication;"
```

### Check Publication Tables
```bash
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SELECT schemaname, tablename FROM pg_publication_tables WHERE pubname = 'healthcare_cdc_publication';"
```

### Check Replication Slots
```bash
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SELECT slot_name, slot_type, active FROM pg_replication_slots;"
```

### Check Healthcare Table Row Counts
```bash
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "SELECT schemaname, tablename, n_live_tup as row_count FROM pg_stat_user_tables WHERE schemaname = 'healthcare';"
```

### Quick Health Check (All-in-One)
```bash
PGPASSWORD='your-password' psql -h your-endpoint -p 5432 -U postgres -d postgres -c "
SELECT
    current_setting('wal_level') AS wal_level,
    (SELECT count(*) FROM pg_publication) AS publication_count,
    (SELECT count(*) FROM pg_replication_slots) AS active_slots,
    (SELECT count(*) FROM healthcare.patients) as patients,
    (SELECT count(*) FROM healthcare.appointments) as appointments;"
```

---

**Document Created:** November 18, 2025  
**Tested With:** PostgreSQL 17.6 (AWS RDS)  
**Demo:** Snowflake Openflow PostgreSQL CDC Quickstart  
**Repository:** [sfguide-getting-started-openflow-postgresql-cdc](https://github.com/Snowflake-Labs/sfguide-getting-started-openflow-postgresql-cdc)

