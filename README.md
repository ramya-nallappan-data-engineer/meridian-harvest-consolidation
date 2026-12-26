# Meridian Harvest: commercial data consolidation

Consolidates contracts from AsterTrade, BluePeak and CinderFlow into one analytical model, using Python and DuckDB. Runs locally, no paid infrastructure.

## How to run

1. Python 3.9 or newer, then `pip install -r requirements.txt`
2. Copy the supplied CSVs into `data/sources/` and `data/reference/`
3. From the project root: `python src/run_all.py`

Outputs are written to `output/` and kept as tables in `meridian.duckdb`:

| Table | Content |
|---|---|
| `fact_commercial_contract` | latest clean version of each contract line |
| `fact_contract_history` | every clean version |
| `dq_quarantine` | rows held back, with all reasons |
| `dq_summary` | reject counts by source and reason |

Re-running is safe: files already loaded are skipped and reference data is reloaded in full.

## Result on the supplied data

| Source | Current contracts in the fact table |
|---|---|
| AsterTrade | 145 |
| BluePeak | 128 |
| CinderFlow | 119 (182 lines) |

455 current rows, 736 history rows, 181 quarantined rows.

## Design

Raw (everything as text) -> staging per source -> conform (global IDs, metric tonnes, quality reasons) -> silver or quarantine -> one gold model. Diagrams: [docs/architecture.md](docs/architecture.md).

## Key decisions

- **Never guess.** Unmapped codes, unknown values and impossible dates go to quarantine. Reference data belongs to its owners, so I do not patch gaps in code.
- **Current is flagged before quarantine.** If the latest version of a contract fails, an older clean version is never shown as current. The contract is absent from the current table and listed in quarantine.
- **Version rules.** AsterTrade: `revision`, with `modified_at` to break ties. BluePeak: `coalesce(revised_ts, entered_ts)`. CinderFlow: state from the latest event, quantities from the latest NEW or AMEND.
- **One bad CinderFlow line holds back the whole deal version**, so no deal is half reported.
- **Quantities** are kept as received and also converted to metric tonnes.

## Assumptions to confirm with data owners

- BluePeak slash dates are read as dd/mm, and as mm/dd only when dd/mm is impossible. `entered_ts` supports this.
- `Dec-26` means December 2026. A quarter means its first to last day.
- `P` (BluePeak side) means purchase. `Closed` and `COMPLETED` mean settled.
- Price is not converted. Only BluePeak states what the price is per. For MT lines I assume per MT, and leave the price unit empty otherwise.
- `TON` is converted as a US short ton, as the reference table says. Many CinderFlow headers total `TON` lines as metric tonnes, so these are flagged `HEADER_TREATS_TON_AS_MT`.
- CinderFlow trade dates are taken in UTC.
- Currencies are kept as received because no FX rates were supplied.
- A deal with no NEW event is kept and flagged `MISSING_NEW_EVENT`.

## Not implemented, because of the timebox

Automated tests, incremental processing, orchestration, FX conversion, price normalisation, history of reference data changes, alerting. SQL files are split on `;`, which is fine at this size but not a general SQL parser.

## For production

See the second diagram in `docs/architecture.md`. First priorities: data contracts with each source, incremental MERGE, reject-rate thresholds before publishing, and a replay process for quarantine.

## Use of AI

I used Claude to understand the data, to draft a large part of the SQL, Python, diagrams and this README, and to debug. I ran each step, checked the outputs, wrote and corrected some of the parsing and code-mapping rules, and reviewed the design decisions.
