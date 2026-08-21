# Troubleshooting — every error met and solved in live verification

## CDAPI / repository

| Error | Cause | Fix |
|-------|-------|-----|
| `CDR-00100: Workarea context has not been set` | missing workarea context | `jr_context.set_workarea('<WORKAREA>')` BEFORE `cdapi.initialize` |
| `ORA-00001: unique constraint (...SDD_ATT_RUK)` (or another `*_RUK`) | same CIO record reused for two `ins` calls — it keeps id/irid/ivid of the first | reset the record before each `ins` (`rec := rec0;` where rec0 is a pristine variable) and set ALL properties + indicators again |
| `PLS-00302: component 'INS' must be declared` on `ciomodule_component` | CIOMODULE_COMPONENT is abstract (no ins) | create components with `ciospecific_mco` (also carries `general_module_reference`) |
| `CDA-01301: PREFERENCE_SET_USAGE_FOR: Property must not be NULL` | missing usage_for | set `'GEM'` (module) or `'MCO'` (component) |
| `ORA-01400: cannot insert NULL into ...I$SDD_TRG.PURPOSE` | database trigger without purpose | set `trg.v.purpose` |
| `RME-00011: Operation 'ins' on <TYPE> has failed` | wrapper error — real cause is the NEXT message on the stack | always drain the stack: `while cdapi.stacksize > 0 loop dbms_output.put_line(cdapi.pop_instantiated_message); end loop;` |
| `validate_activity` returns `N` with no clear reason | violations sit in CI_VIOLATIONS | `cdapi.violations_to_stack` then drain the stack |

## Forms Generator (CDG codes)

| Error | Cause | Fix |
|-------|-------|-----|
| `CDG-01199: Block ... will have no queryable item` + `CDG-01195: Failed to compile` | items without `select_flag='Y'` | select Y on all items, hidden ones included |
| `CDG-01195` and `<form>.err` says `identifier '<TABLE>' must be declared` | physical table missing on the DB the form compiles against | create table (and sequence, triggers) there |
| layout collapses into a stack (prompts above fields, one item per line) | items without `display_width` inherit column width (e.g. 100) > canvas width → WRAP LINE breaks each one | set explicit `display_width` on all visible items |
| `CDG-01352: Set Placement ... New Content Canvas` | inclusion without `req_placement` | `req_placement='NEW PAGE'` for the first component |
| `CDG-00052/53: window too small` | window without dimensions | set `req_width`/`req_height` (copy an existing form) |
| `CDG-03484: Overflow/Height default` | component without overflow | `req_overflow='WRAP LINE'` |
| `CDG-03279/01247: mandatory item not enterable` (key column) | key NOT NULL, item hidden/non-insertable | harmless when a BEFORE INSERT trigger fills the key on the DB (the standard legacy pattern) |
| `CDG-00045: Unrecognized comment tag` | site form template quirk | harmless, appears for existing forms too |
| `CDG-03500: could not save adjustments` | generator cannot write its computed adjustments back to the repository | harmless — adjustments are applied to the generated form anyway |

## Physical DDL

| Error | Cause | Fix |
|-------|-------|-----|
| `ORA-01758: table must be empty to add mandatory (NOT NULL) column` | table already has rows | three steps: `alter table add` (nullable) → backfill `update` → `alter table modify (... not null)`; then `alter trigger ... compile` if a trigger was created before the columns |
| `ORA-04098: trigger is invalid` | trigger created before the columns it references | `alter trigger <name> compile` |

## Tooling

| Symptom | Cause | Fix |
|---------|-------|-----|
| `dbms_output` prints nothing | SQLcl via piped stdin does not fetch serveroutput | run PL/SQL blocks with `sqlplus -S` |
| `ORA-00911/00942` on `I$SDD_...` names | PowerShell interpolates `$` inside `echo "..."` | write the script to a file and pipe it |
| `java.io.IOException: Incorrect function` from SQLcl with `@script` | SQLcl on Windows without a stdin console | always pipe scripts, don't use `@` |
| stored procedure gets `ORA-00942` on CI views the user CAN query interactively | roles are not active inside definer-rights stored procedures | direct grants on the needed CI views to the procedure owner |
| `ORA-27486: insufficient privileges` on `dbms_scheduler.create_job` | no CREATE JOB privilege | fall back to `dbms_job.submit` |

## Debugging method

When you don't know which properties a CIO record supports or which values are valid: (1) read the package spec from `all_source` — the `type rm_values is record` section lists every property; (2) query an existing element of the same type through its CI view and copy its values — the most reliable source of the site standard is a working element, not documentation.
