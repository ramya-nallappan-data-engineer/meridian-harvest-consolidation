# Architecture

## The prototype (what is in this repository)

```mermaid
flowchart LR
    subgraph Files
        A[AsterTrade CSV]
        B[BluePeak CSV]
        C[CinderFlow headers and lines CSV]
        R[Reference CSV]
    end
    A & B & C --> RAW[Raw tables<br/>all text, plus file name and extract date]
    R --> REF[Reference tables<br/>reloaded each run]
    RAW --> STG[Staging per source<br/>clean, type, pick versions]
    STG --> CON[Conform per source<br/>global IDs, MT, DQ reasons]
    REF --> CON
    CON --> SIL[Silver per source]
    CON --> Q[Quarantine per source]
    SIL --> CUR[fact_commercial_contract<br/>latest version]
    SIL --> HIS[fact_contract_history<br/>all versions]
    Q --> DQ[dq_quarantine and dq_summary]
```

Grain of both fact tables: one row per contract line per version. AsterTrade and BluePeak have one line per contract.

## How I would run this in production

```mermaid
flowchart LR
    SRC[Source systems] -->|daily file drop| LAND[Object storage<br/>immutable landing]
    LAND -->|file arrival trigger| ORCH[Orchestrator<br/>Airflow or Databricks Workflows]
    ORCH --> BRZ[Bronze<br/>Delta, append only]
    BRZ --> SLV[Silver<br/>incremental MERGE per source]
    MDM[Reference data<br/>owned by governance] --> SLV
    SLV --> GLD[Gold<br/>current and history SCD2]
    SLV --> QUA[Quarantine]
    QUA -->|steward fixes source or reference data, then replay| SLV
    GLD --> BI[Analytics users]
    ORCH --> MON[Monitoring<br/>row counts, reject rate, late or missing files]
```

| Concern | Prototype | Production |
|---|---|---|
| Storage | one DuckDB file | object storage with Delta tables |
| Loading | skips files already loaded | checkpointed incremental ingestion |
| Transform | views rebuilt on each run | incremental MERGE on the contract key |
| Schema change | new columns added and logged | the same, plus an alert and a data contract per source |
| Data quality | quarantine table | thresholds that stop a publish, owner per reason, replay |
| New source system | one set of SQL files plus one union line in gold | the same pattern, driven by configuration |
