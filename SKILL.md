---
name: oracle-designer-cdapi
description: Work with an Oracle Designer (6i/9i/10g) repository programmatically via its CDAPI/CIO PL/SQL API - read, create and modify entities, attributes, tables, columns, domains, keys, sequences, database triggers, form module definitions and preference sets, entirely through SQL, without the Designer GUI. Use PROACTIVELY whenever the user mentions Oracle Designer, CDAPI, a Designer repository, CI_ views or CIO packages, workareas, ER diagrams, creating or fixing entities/tables/modules in Designer, Form Generator errors (CDG-*), or asks why a form will not generate.
---

# Oracle Designer CDAPI — programmatic repository development

The full cycle entity → table → sequence/triggers → form definition can be done programmatically. Only two things remain manual: running client-side generators (Forms Generator, DDL Generator) and drawing diagram layouts. Everything in this skill was verified live against a Designer 10g repository.

## Connection and tooling

- Connect with a regular repository user (repository-user role suffices; owner/admin access is not needed): `sqlplus <USER>/<PASS>@<REPO_DB>`.
- Run PL/SQL blocks that print output through **sqlplus**, not SQLcl — SQLcl swallows `dbms_output` when fed via piped stdin. Plain SELECTs work in either.
- On Windows/PowerShell, write scripts containing `$` object names (`I$SDD_...`) to a file and pipe it (`Get-Content script.sql | sqlplus -S ...`) — inline `echo "..."` interpolates `$`.

## Architecture (all reachable from a SQL session)

- **CI_* views** (~700) — reading: `ci_entities`, `ci_attributes`, `ci_table_definitions`, `ci_columns`, `ci_constraints`, `ci_tables_entities`, `ci_domains`, `ci_sequences`, `ci_database_triggers`, `ci_plsql_modules`, `ci_general_modules`, `ci_module_components`, `ci_module_component_inclusions`, `ci_module_detail_table_usages`, `ci_data_bound_items`, `ci_windows`, `ci_preference_sets`, `ci_preference_set_usages`, `ci_application_systems`, `ci_diagrams`, `ci_diagram_element_usages` …
- **CIO* packages** (~200) — writing: one package per element type, each with `ins/upd/del/sel` and a record type `data` (sub-record `v` = values, `i` = boolean indicators).
- **CDAPI** — transactions: `initialize`, `open_activity`, `validate_activity`, `close_activity`, `abort_activity`, plus `move_pac`/`share_pac` (ownership) and `power_delete`.
- **JR_CONTEXT** — session context: `set_workarea` (mandatory before anything).
- **RMOTEXT** — text content of elements (PL/SQL trigger bodies etc.): `writeall`, `truncall`, `readall`.

The API is self-documenting. Read any record structure from the database:
```sql
select text from all_source
where owner = '<REPO_OWNER>' and name = 'CIOENTITY' and type = 'PACKAGE' order by line;
```
The `type rm_values is record` section lists every settable property.

## The universal write pattern

```sql
declare
   ent  cioentity.data;
   ent0 cioentity.data;   -- pristine record for resetting between inserts!
   st   varchar2(10);
   wa   varchar2(2000);
begin
   jr_context.set_workarea('<WORKAREA>');   -- without this: CDR-00100
   cdapi.initialize('<APP>');               -- context application = owner of new elements
   cdapi.open_activity;

   ent.v.name := 'MY ENTITY';  ent.i.name := true;   -- every property: value + indicator
   cioentity.ins(null, ent);                          -- fills ent.v.id / ent.v.irid

   cdapi.validate_activity(st, wa);
   if st = 'Y' then
      cdapi.close_activity(st);
      if st = 'Y' then commit; else cdapi.abort_activity; end if;
   else
      while cdapi.stacksize > 0 loop
         dbms_output.put_line('VIOLATION: ' || cdapi.pop_instantiated_message);
      end loop;
      cdapi.abort_activity;
   end if;
end;
/
```

Find the workarea name: `select name from <REPO_OWNER>.i$sdd_workareas;` — many sites run a single `GLOBAL SHARED WORKAREA`.

## Discovery before writing (the method)

Documentation for Designer is gone; the repository itself replaces it:
1. Read the CIO spec from `all_source` for available properties.
2. Copy an existing sibling element as the site standard — query an existing table/module of the same kind via CI views and mirror its domains, naming, flags, dimensions, preference sets. Find the site's domains and preference sets by usage count (queries in [references/procedures.md](references/procedures.md)).
3. Write in one small validated activity per logical change; verify with CI views after each step.

## Key sequences

1. **A table "like the others"**: entity + attributes (with domains) → table + columns (domains, surrogate-key column) + PK + key component → table–entity mapping (`ciotable_entity`) → sequence + `column.sequence_reference` → PLM module + database trigger for ID filling → audit columns + audit trigger. Details per element: [references/procedures.md](references/procedures.md).
2. **A form module**: general module → window → component via `ciospecific_mco` (NOT `ciomodule_component` — it has no `ins`!) → component inclusion → BASE table usage → bound items with `select_flag='Y'` and explicit `display_width` → preference set usages (module-level and component-level, `preference_set_usage_for` mandatory).
3. **Physical DDL on the target database** (table, sequence, triggers) — without it the Forms Generator fails compiling `.fmb → .fmx` (`identifier must be declared` in the generator's `.err` log).

Read [references/procedures.md](references/procedures.md) before creating anything; read [references/troubleshooting.md](references/troubleshooting.md) on the first error instead of guessing. Proven templates with placeholders are in [templates/](templates/).

## Safety rules for a live shared repository

- Never write directly into `I$SDD_*` tables — API only. Direct DML bypasses validation and versioning.
- Test in a scratch application (or a cloned repository) before touching real applications; use obvious test names.
- Resolve every foreign element ID by name via `select ... into` (fails on 0 or 2+ rows) — never hardcode raw IDs; assert parentage before every `upd`.
- Log every `ins`/`upd` with `dbms_output`; one logical change per script per activity.
- After every session run the change-audit report ([templates/05_change_audit.sql](templates/05_change_audit.sql)): everything the user changed in the period, across all element types. Compare against intended scope the same day.
- For permanent history (the repository only keeps the LAST change per element), install the change-log table + nightly job ([templates/06_change_log_job.sql](templates/06_change_log_job.sql)). Note: roles are not active inside stored procedures — the log procedure needs direct grants on the CI views it reads.
- Know your restore path (nightly DB backup / datapump export of the repository schema) before writing; CDAPI `abort_activity` is all-or-nothing within one activity, and logged IDs allow immediate `del` of freshly created elements.

## What the API cannot do

- Diagram layouts (binary segments) — a new entity must be dragged onto a diagram manually.
- Client-side generation (.fmb, DDL) — prepare complete definitions, let the human press Generate, then read the generator output and `.err` log and fix the repository accordingly.
