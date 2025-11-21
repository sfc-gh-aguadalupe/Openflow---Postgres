# Snowflake Openflow SPCS - PostgreSQL CDC Quickstart

Complete setup guide for streaming PostgreSQL database changes into Snowflake using **Openflow SPCS** (Snowpark Container Services) with real-time Change Data Capture (CDC).

## 🚀 Quick Start

**New to this setup? Start here:**

1. **[PostgreSQL Setup](postgresql/)** - Configure your PostgreSQL database for CDC
2. **[Snowflake Setup](snowflake/)** - Follow the step-by-step Openflow SPCS setup

**Total Setup Time:** ~45 minutes

---

## 📁 Repository Structure

```
.
├── README.md                          # ← You are here
│
├── postgresql/                        # PostgreSQL Database Setup
│   ├── README.md                      # PostgreSQL configuration guide
│   ├── init_healthcare.sql            # Sample healthcare database schema
│   └── live_appointments_demo.sql     # CDC demo script (generates events)
│
├── snowflake/                         # Snowflake & Openflow SPCS Setup
│   ├── README.md                      # ⭐ START HERE - Step-by-step guide
│   ├── setup_script.sql               # Complete SQL setup script
│   ├── detailed_guide.md              # Detailed reference & troubleshooting
│   ├── snowflake_setup.sql            # Original guide setup (reference)
│   ├── verify_snapshot.sql            # Data verification queries
│   └── analytics_queries.sql          # Sample analytical queries
│
├── semantic-models/                   # Snowflake Intelligence
│   └── healthcare_cdc_semantic_model.yaml  # Semantic model for AI queries
│
└── getting-started-with-openflow-postgresql-cdc.md  # Original detailed guide
```

---

## 📖 Setup Guides

### Option 1: Step-by-Step Interactive Setup (Recommended)

Follow the guides in order:

1. **[PostgreSQL Setup Guide](postgresql/README.md)**
   - **New users:** Create AWS RDS PostgreSQL instance from scratch
   - **Existing users:** Configure AWS RDS or other PostgreSQL instance
   - Enable logical replication
   - Initialize healthcare demo database
   - Create CDC publication

2. **[Snowflake Setup Guide](snowflake/README.md)** ⭐
   - Core Openflow SPCS setup
   - Create deployment and runtime
   - Configure PostgreSQL CDC connector
   - Verify data flow

### Option 2: SQL Script Only

If you prefer to run SQL directly:
- **PostgreSQL**: Run [`postgresql/init_healthcare.sql`](postgresql/init_healthcare.sql)
- **Snowflake**: Run [`snowflake/setup_script.sql`](snowflake/setup_script.sql)

---

## 🎯 What You'll Build

### Architecture

```
PostgreSQL (AWS RDS)          Openflow Runtime            Snowflake
     │                              │                         │
     ├─ Logical Replication  ─────►│◄───── SPCS ────────────┤
     │                              │                         │
     ├─ CDC Publication             ├─ PostgreSQL Connector   │
     │                              ├─ Snowpipe Streaming     │
     │                              └─ Real-time Ingestion    │
     │                                                        │
     └─ healthcare_cdc_publication ──────────────────────────► OPENFLOW.healthcare.*
```

### Sample Dataset

The demo includes a **healthcare database** with:
- 👥 **Patients** - Patient demographics
- 👨‍⚕️ **Doctors** - Healthcare providers
- 📅 **Appointments** - Scheduled visits
- 🏥 **Visits** - Completed appointments

**CDC captures changes in real-time** - inserts, updates, and deletes flow automatically to Snowflake.

### Test CDC in Action

After setup, test real-time CDC:
1. **Run on PostgreSQL**: [`postgresql/live_appointments_demo.sql`](postgresql/live_appointments_demo.sql)
2. **Watch in Snowflake**: [`snowflake/verify_snapshot.sql`](snowflake/verify_snapshot.sql)
3. **Analyze**: [`snowflake/analytics_queries.sql`](snowflake/analytics_queries.sql)

---

## ✅ Prerequisites

### Snowflake Account
- Production account (trials not supported)
- ACCOUNTADMIN role or equivalent
- AWS or Azure Commercial Region
- Snowflake CLI installed ([installation guide](https://docs.snowflake.com/en/developer-guide/snowflake-cli-v2/index))

### PostgreSQL Database
- **Option 1:** Create a new AWS RDS PostgreSQL instance (instructions included in [PostgreSQL Setup Guide](postgresql/README.md))
- **Option 2:** Use existing PostgreSQL 12+ (tested with PostgreSQL 17)
  - Cloud-hosted: AWS RDS, GCP Cloud SQL, or Azure Database
  - Network accessible from Snowflake
  - Admin/superuser access for configuration

### Tools
- Terminal/Command Line
- Snowsight (Snowflake Web UI)
- PostgreSQL client (`psql`)

---

## 🆘 Troubleshooting

Common issues and solutions:

### "Authorization failed after retry"
**Cause:** Missing OWNERSHIP permission on database/schema  
**Solution:** See [Snowflake Setup Guide - Troubleshooting](snowflake/README.md#troubleshooting)

### "Cannot access runtime with MFA"
**Cause:** User default role is ACCOUNTADMIN  
**Solution:** Change default role to OPENFLOW_ADMIN

### "Controller Services disabled"
**Cause:** Services not enabled in connector config  
**Solution:** Enable all controller services before starting connector

**For detailed troubleshooting:** See [`snowflake/detailed_guide.md`](snowflake/detailed_guide.md)

---

## 📚 Additional Resources

### Snowflake Documentation
- [Openflow SPCS Overview](https://docs.snowflake.com/en/user-guide/data-integration/openflow/)
- [Getting Started with Openflow SPCS](https://www.snowflake.com/en/developers/guides/getting-started-with-openflow-spcs/)
- [Snowpipe Streaming](https://docs.snowflake.com/en/user-guide/data-load-snowpipe-streaming)

### PostgreSQL Resources
- [Logical Replication](https://www.postgresql.org/docs/current/logical-replication.html)
- [AWS RDS PostgreSQL](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/CHAP_PostgreSQL.html)
- [PostgreSQL Publications](https://www.postgresql.org/docs/current/sql-createpublication.html)

---

## 🔍 What's Inside Each Folder

### [`postgresql/`](postgresql/)
Complete PostgreSQL database configuration:
- Setting up logical replication
- Granting replication privileges
- Creating CDC publication
- Sample healthcare database schema
- Validation queries

### [`snowflake/`](snowflake/)
Complete Snowflake & Openflow SPCS setup:
- Core Openflow infrastructure
- Deployment and runtime creation
- PostgreSQL CDC connector configuration
- Permissions and ownership setup
- Data verification queries
- Sample analytics queries

### [`semantic-models/`](semantic-models/)
Snowflake Intelligence semantic models:
- Healthcare data model definitions
- Relationships and metrics
- Natural language query support

---

## 🎓 Learning Path

### Beginner Path
1. Read this README
2. Follow [PostgreSQL Setup](postgresql/README.md)
3. Follow [Snowflake Setup](snowflake/README.md)
4. Run verification queries
5. Explore sample analytics

### Advanced Path
1. Review [Detailed Guide](snowflake/detailed_guide.md)
2. Understand permissions model
3. Customize for your use case
4. Add additional connectors
5. Implement custom transformations

---

## 🤝 Support

### Getting Help
- **Issues:** Check [Troubleshooting sections](snowflake/README.md#troubleshooting)
- **Logs:** Review `OPENFLOW.OPENFLOW.EVENTS` table
- **Documentation:** See [Snowflake Openflow Docs](https://docs.snowflake.com/en/user-guide/data-integration/openflow/)

### Contributing
This is a quickstart guide. For production use:
- Review and customize security settings
- Adjust resource sizing
- Implement monitoring and alerting
- Follow your organization's governance policies

---

## 🚀 Get Started Now

Ready to begin? **[Start with PostgreSQL Setup →](postgresql/README.md)**

Or jump directly to **[Snowflake Setup →](snowflake/README.md)** if PostgreSQL is already configured.

---

**Questions?** Review the [Detailed Guide](snowflake/detailed_guide.md) for in-depth explanations and advanced troubleshooting.
