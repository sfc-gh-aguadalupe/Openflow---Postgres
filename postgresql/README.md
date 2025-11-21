# PostgreSQL CDC Setup & Validation Guide

This document provides complete instructions for setting up and validating an AWS RDS PostgreSQL instance for Change Data Capture (CDC) with Snowflake Openflow.

---

## Table of Contents

**New Users (No PostgreSQL Instance Yet):**
- [0. Create AWS RDS PostgreSQL Instance](#0-create-aws-rds-postgresql-instance-new-users)

**Existing PostgreSQL Users:**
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

## 0. Create AWS RDS PostgreSQL Instance (New Users)

> **Skip this section if:** You already have an AWS RDS PostgreSQL instance. Jump to [Prerequisites](#1-prerequisites).

This section walks you through creating a new AWS RDS PostgreSQL instance configured for Change Data Capture (CDC).

### Prerequisites for AWS RDS Creation

Before starting, ensure you have:

- ✅ **AWS Account** with console access
- ✅ **IAM permissions** to create RDS instances, parameter groups, and security groups
- ✅ **AWS Region selected** (e.g., `us-east-1`, `us-east-2`, `us-west-2`)
- ✅ **Basic networking knowledge** (VPC, subnets, security groups)

**Estimated Time:** 15-20 minutes

---

### Step 0.1: Create Custom Parameter Group

AWS RDS requires a custom parameter group to enable logical replication for CDC.

#### Navigate to Parameter Groups

1. Sign in to **AWS Console**: https://console.aws.amazon.com/
2. Navigate to **Services** → **RDS** → **Parameter groups**
3. Click **Create parameter group**

#### Create Parameter Group

Configure the parameter group:

| Setting | Value |
|---------|-------|
| **Parameter group family** | `postgres17` (or match your desired PostgreSQL version: 12, 13, 14, 15, 16, 17) |
| **Type** | `DB Parameter Group` |
| **Group name** | `openflow-postgres-cdc-params` |
| **Description** | `PostgreSQL parameter group with logical replication enabled for CDC` |

Click **Create**.

#### Modify Parameter Group for Logical Replication

1. Click on your newly created parameter group: `openflow-postgres-cdc-params`
2. Click **Edit parameters**
3. Search for and modify these parameters:

| Parameter Name | Value | Description |
|----------------|-------|-------------|
| **`rds.logical_replication`** | `1` | **REQUIRED** - Enables logical replication and sets `wal_level = logical` |
| **`max_replication_slots`** | `20` | Maximum number of replication slots (default: 20) |
| **`max_wal_senders`** | `35` | Maximum number of WAL sender processes (default: 35) |

4. Click **Save changes**

> **Why these parameters?**
>
> - `rds.logical_replication = 1` is the **critical** setting that enables CDC on AWS RDS PostgreSQL. This automatically sets `wal_level = logical` and enables the necessary WAL streaming.
> - `max_replication_slots` defines how many CDC connections can be active simultaneously
> - `max_wal_senders` defines how many processes can stream WAL data

✅ **Checkpoint:** Parameter group created with `rds.logical_replication = 1`

---

### Step 0.2: Create Security Group

Create a security group that allows PostgreSQL traffic.

#### Navigate to Security Groups

1. AWS Console → **Services** → **EC2** → **Security Groups**
2. Click **Create security group**

#### Configure Security Group

| Setting | Value |
|---------|-------|
| **Security group name** | `openflow-postgres-cdc-sg` |
| **Description** | `Security group for PostgreSQL CDC demo - allows port 5432` |
| **VPC** | Select your default VPC or the VPC where you want to run RDS |

#### Add Inbound Rule

Click **Add rule** under **Inbound rules**:

| Setting | Value |
|---------|-------|
| **Type** | `PostgreSQL` |
| **Protocol** | `TCP` |
| **Port range** | `5432` (auto-filled) |
| **Source** | `0.0.0.0/0` (Anywhere IPv4) - **for demo only** |

> **⚠️ SECURITY WARNING - PRODUCTION:**
>
> Using `0.0.0.0/0` allows connections from anywhere and is **NOT recommended for production**. For production use:
>
> - Use your specific IP address or IP range
> - Use Snowflake's SPCS IP ranges (region-specific)
> - Configure VPC peering for private connectivity
> - Use AWS PrivateLink for enhanced security
>
> **For this demo/quickstart:** `0.0.0.0/0` is acceptable to simplify setup and testing.

Click **Create security group**.

✅ **Checkpoint:** Security group created allowing inbound traffic on port 5432

---

### Step 0.3: Launch RDS PostgreSQL Instance

Now create the actual PostgreSQL database instance.

#### Navigate to RDS Databases

1. AWS Console → **Services** → **RDS** → **Databases**
2. Click **Create database**

#### Choose Database Creation Method

- **Creation method**: Select **Standard create** (not Easy create - we need full control)

#### Engine Options

| Setting | Value |
|---------|-------|
| **Engine type** | `PostgreSQL` |
| **Engine version** | `PostgreSQL 17.2-R3` (or latest 17.x version) |

> **Note:** This guide is tested with PostgreSQL 17, but versions 12, 13, 14, 15, and 16 also work. Choose the version that matches your parameter group family.

#### Templates

- Select **Free tier** (if eligible and testing)
- Or select **Dev/Test** (for non-production)
- Or select **Production** (for production workloads)

#### Settings

| Setting | Value |
|---------|-------|
| **DB instance identifier** | `openflow-postgres-cdc-demo` |
| **Master username** | `postgres` (default recommended) |
| **Master password** | Choose a strong password (save this securely!) |
| **Confirm password** | Re-enter your password |

> **💡 Password Tip:** Avoid passwords with only special characters like backslashes (`\`) if possible, or use the `PGPASSWORD` environment variable method shown later in this guide. For example: `MySecurePass123!` works well.

#### Instance Configuration

**For Free Tier:**
- **DB instance class**: `db.t3.micro` or `db.t4g.micro` (free tier eligible)

**For Dev/Test or Production:**
- **DB instance class**: `db.t3.medium` or larger
- **Burstable classes**: `db.t3` family (cost-effective for testing)
- **General Purpose**: `db.m5` or `db.m6g` family (production)

#### Storage

| Setting | Value |
|---------|-------|
| **Storage type** | `General Purpose SSD (gp3)` (recommended) |
| **Allocated storage** | `20 GiB` (minimum, adjust as needed) |
| **Storage autoscaling** | ✅ Enable (optional, recommended) |
| **Maximum storage threshold** | `100 GiB` (if autoscaling enabled) |

#### Connectivity

| Setting | Value |
|---------|-------|
| **Compute resource** | `Don't connect to an EC2 compute resource` |
| **Network type** | `IPv4` |
| **Virtual private cloud (VPC)** | Default VPC (or your preferred VPC) |
| **DB subnet group** | `default` (or create a new one) |
| **Public access** | **Yes** ⚠️ (required for this demo) |
| **VPC security group** | Select **Choose existing** |
| **Existing VPC security groups** | Select `openflow-postgres-cdc-sg` (created earlier) |
| **Remove default security group** | ✅ Remove the default security group |
| **Availability Zone** | `No preference` |
| **Database port** | `5432` (default) |

> **⚠️ Public Access for Demo:**
>
> **Public access = Yes** is required for this quickstart to allow:
> - Your local machine to connect for testing
> - Snowflake SPCS to connect for CDC
>
> **For production:** Use VPC peering or AWS PrivateLink for private connectivity.

#### Database Authentication

| Setting | Value |
|---------|-------|
| **Database authentication** | `Password authentication` (default) |

Leave IAM authentication and Kerberos unchecked for this demo.

#### Additional Configuration

**Expand "Additional configuration":**

| Setting | Value |
|---------|-------|
| **Initial database name** | `postgres` (default) |
| **DB parameter group** | Select `openflow-postgres-cdc-params` (created in Step 0.1) ⚠️ **CRITICAL** |
| **Backup retention period** | `7 days` (default) |
| **Enable encryption** | ✅ (recommended, default) |
| **Enable Performance Insights** | ✅ (optional, helpful for monitoring) |
| **Enable Enhanced monitoring** | ✅ (optional, 60 seconds granularity) |
| **Enable auto minor version upgrade** | ✅ (recommended) |

> **🚨 CRITICAL:** You **must** select your custom parameter group `openflow-postgres-cdc-params` under **DB parameter group**. If you leave it as `default`, logical replication will NOT be enabled.

#### Estimated Monthly Costs

Review the cost estimate in the right panel. For reference:
- **Free tier (db.t3.micro, 20GB)**: $0/month (if eligible)
- **db.t3.medium (20GB, single-AZ)**: ~$60-80/month
- **db.m5.large (100GB, multi-AZ)**: ~$200-300/month

#### Create Database

Click **Create database** (bottom right).

**Wait for creation**: This takes **5-10 minutes**. The status will show:
- `Creating` → `Backing-up` → `Available`

✅ **Checkpoint:** RDS instance created and status shows **Available**

---

### Step 0.4: Verify Instance is Running

Once the instance is created, verify its configuration.

#### Check Instance Status

1. AWS Console → **RDS** → **Databases**
2. Click on `openflow-postgres-cdc-demo`
3. **Status** should show: **Available** (green)

#### Note Connection Details

Under **Connectivity & security** tab, note these values:

| Detail | Example Value |
|--------|---------------|
| **Endpoint** | `openflow-postgres-cdc-demo.abc123xyz.us-east-1.rds.amazonaws.com` |
| **Port** | `5432` |
| **VPC** | `vpc-12345678` |
| **Public accessibility** | `Yes` |
| **VPC security groups** | `openflow-postgres-cdc-sg` |

**Save the endpoint** - you'll need this for connecting!

#### Verify Parameter Group

1. In the **Configuration** tab
2. Check **Parameter group**: Should show `openflow-postgres-cdc-params` (not `default`)

If it shows `default`, you need to:
1. Click **Modify**
2. Change **DB parameter group** to `openflow-postgres-cdc-params`
3. Click **Continue** → **Apply immediately** → **Modify DB instance**
4. **Reboot** the instance after modification (Actions → Reboot)

#### Verify Security Group

1. In the **Connectivity & security** tab
2. Click on the security group link (e.g., `openflow-postgres-cdc-sg`)
3. Check **Inbound rules**: Should show PostgreSQL (5432) from `0.0.0.0/0`

✅ **Checkpoint:** Instance is available, parameter group is correct, security group allows port 5432

---

### Step 0.5: Wait for Reboot (If Parameter Group Changed)

If you had to change the parameter group after creation, you **must reboot** the instance for the changes to take effect.

#### Reboot the Instance

1. Select your instance: `openflow-postgres-cdc-demo`
2. Click **Actions** → **Reboot**
3. Confirm reboot
4. Wait 2-3 minutes for instance to restart

**Status will show:** `Rebooting` → `Available`

> **Why reboot?** Parameter changes like `rds.logical_replication` require a restart of the PostgreSQL engine to take effect.

---

### Step 0.6: Verify Logical Replication is Enabled

After the instance is available (and rebooted if parameter group was changed), verify that logical replication is actually enabled.

You'll do this in the next section after installing the PostgreSQL client. For now:

✅ **RDS Instance Creation Complete!**

**What you have:**
- ✅ AWS RDS PostgreSQL 17 instance running
- ✅ Custom parameter group with `rds.logical_replication = 1`
- ✅ Security group allowing connections on port 5432
- ✅ Public endpoint accessible for connections
- ✅ Master username and password saved

**Your Connection Details:**
```
Endpoint: openflow-postgres-cdc-demo.abc123xyz.us-east-1.rds.amazonaws.com
Port: 5432
Database: postgres
Username: postgres
Password: <your-password>
```

**Next Steps:**
- Continue to [Section 1: Prerequisites](#1-prerequisites) to validate your setup
- Install PostgreSQL client tools
- Test connectivity
- Initialize the healthcare database

---

## 1. Prerequisites

> **New to PostgreSQL?** If you just completed [Section 0: Create AWS RDS PostgreSQL Instance](#0-create-aws-rds-postgresql-instance-new-users), you already have everything below! Continue to [Section 2: Install PostgreSQL Client](#2-install-postgresql-client).

Before starting this section, ensure you have:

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
>
> **Don't have a PostgreSQL instance yet?** Go back to [Section 0: Create AWS RDS PostgreSQL Instance](#0-create-aws-rds-postgresql-instance-new-users).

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

