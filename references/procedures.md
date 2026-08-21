# Procedures per element type

All element IDs are number(38). `ins(null, rec)` fills `rec.v.id` and `rec.v.irid` (equal at version 1). References between elements use `id`; RMOTEXT and move/share_pac use `irid`.

## Discover your site's constants first

Never hardcode another site's IDs. Discover:

```sql
-- workarea
select name from <REPO_OWNER>.i$sdd_workareas;
-- applications
select name from ci_application_systems order by name;
-- most-used domains (your site's standard types)
select d.name, d.id, count(*) from ci_columns c, ci_domains d
where c.domain_reference = d.id group by d.name, d.id order by count(*) desc;
-- most-used preference sets on form modules / components
select ps.name, psu.preference_set_reference, count(*)
from ci_preference_set_usages psu, ci_preference_sets ps
where ps.id = psu.preference_set_reference and psu.preference_set_usage_for = 'GEM'
group by ps.name, psu.preference_set_reference order by count(*) desc;
-- the Forms language reference (copy from any existing form module)
select language_reference from ci_general_modules where short_name = '<EXISTING_FORM>';
```

Then pick one existing, well-formed table and form as your reference models and mirror them.

## Entity (CIOENTITY)

Fields: `name` (unique), `short_name` (unique, ≤10), `plural`. Audit attributes do not belong on entities — audit lives on tables.

## Attribute (CIOATTRIBUTE)

Fields: `entity_reference`, `name`, `format` ('NUMBER'/'VARCHAR2'/'DATE'), `maximum_length` (null for DATE), `optional_flag` ('Y'/'N'), `sequence_number` (10, 20, 30 …), `domain_reference`. Reset the record between inserts!

## Table (CIOTABLE_DEFINITION)

Fields: `name`, `alias` (unique), `table_type='TABLE'`, `display_title`, `remark`.

## Column (CIOCOLUMN)

Fields: `table_reference`, `name`, `datatype`, `maximum_length`, `decimal_places`, `null_indicator` ('NOT NULL'/'NULL'), `sequence_number`, `prompt`, `domain_reference`, `sequence_reference` (for a sequence-filled key). A common legacy pattern: surrogate `ID NUMBER(n,0) NOT NULL` first, business columns with domains, audit columns (created/updated timestamp + user) last — copy your reference table.

## Primary key (CIOPRIMARY_KEY_CONSTRAINT + CIOKEY_COMPONENT)

PK: `table_reference`, `name` (site convention, often `<ALIAS>_PK`). Component: `constraint_reference` (= pk id), `column_reference`, `sequence_number=1`.

## Table–entity mapping (CIOTABLE_ENTITY)

Just `table_reference` + `entity_reference` — one row per pair (what the Database Design Transformer records).

## Sequence (CIOSEQUENCE) + ID-filling trigger

1. `ciosequence`: `name` only (site convention, e.g. `<PREFIX>_<ALIAS>_SEQ1`).
2. Column: `upd` with `sequence_reference = seq.v.id`.
3. PLM module (CIOPLSQL_MODULE): `name`/`short_name` = trigger name, `module_type='PLM'`, `purpose` (mandatory text).
4. Body text: `rmotext.writeall(plm.v.irid, 'CDIPLS', 'PLM', '<plsql body>', 32767, n_out);` — to replace an existing body call `rmotext.truncall(irid, 'CDIPLS')` first.
5. Trigger (CIODATABASE_TRIGGER): `name`, `purpose` (**NOT NULL at table level!**), `table_definition_reference`, `plsql_module_reference`, `execute_time='BEFORE'`, `trigger_level='ROW'`, `trigger_on_insert='Y'` (+ `trigger_on_update='Y'` for audit triggers), `enabled_flag='Y'`.

The trigger's DDL header lives as text type `CDIDSC` on the trigger element; the PL/SQL body as `CDIPLS` on the PLM module the trigger references.

## Form module chain

Creation order is fixed: GEM module → WIN window → SMC component → MCN inclusion → MTI table usage → DBI items.

1. **CIOGENERAL_MODULE**: `name`, `short_name` (site convention), `purpose`, `module_type='GEM'`, `general_module_type='DEFAULT'`, `language_reference` (Forms — copy from existing), `top_title`, `short_title`.
2. **CIOWINDOW**: `general_module_reference`, `name`, `title`, `req_width`, `req_height` (copy dimensions from your reference form).
3. **CIOSPECIFIC_MCO** (beware: CIOMODULE_COMPONENT has no `ins`): `general_module_reference`, `name`, `language_reference`, `display_title`, `rows_displayed`, `insert/update/delete/select_flag='Y'`, `autoquery_flag`, `datasource_type='TABLE'`, `req_overflow='WRAP LINE'`.
4. **CIOMODULE_COMPONENT_INCLUSION**: `general_module_reference`, `module_component_reference`, `window_reference`, `mcn_for='MCO'`, `usage_sequence`, `req_placement='NEW PAGE'` for the first component (it needs its own content canvas).
5. **CIOMODULE_DETAIL_TABLE_USAGE**: `module_unit_reference` (= component id), `table_reference`, `usage_type='BASE'` (or 'LOOKUP').
6. **CIODATA_BOUND_ITEM** per column: `module_unit_reference`, `detail_table_usage_reference`, `column_reference`, `name` (= column name), `item_type='DBI'`, `display_type='TEXT'`, `prompt`, `usage_sequence`, flags and widths:
   - visible fields: `display/insert/update/select='Y'` + **explicit `display_width`** — otherwise items inherit the column width and the generator's WRAP LINE breaks the layout into a stack;
   - hidden key/audit fields: `display='N'`, `insert='N'`, `update='N'`, `select='Y'` (select stays Y — a block with no queryable item fails generation).
7. **CIOPREFERENCE_SET_USAGE** (twice): `cielement_reference` + `preference_set_reference` + `preference_set_usage_for` (mandatory): module → 'GEM' + your site's recommended set, component → 'MCO' + your multi-record set. Without these the generated form ignores the site's look and feel.

## Ownership and shortcuts

- `cdapi.move_pac(irid, app_id)` — move ownership to another application.
- `cdapi.share_pac(irid, app_id)` — add a share/link (`ownership_flag='N'` in folder members).
- Call after `cdapi.initialize`, outside open/close_activity, with your own `commit`.
- Verify: `select a.name, m.ownership_flag from <REPO_OWNER>.i$sdd_folder_members m, ci_application_systems a where m.member_object = <element_id> and a.id = m.folder_reference;`

## Physical DDL on the target database

The repository holds design only. For the form to compile and run, create on the compile-target DB: the table (matching the repository definition — ideally via Designer's Server Generator to guarantee consistency), the sequence, and the triggers. If the table already contains rows, add NOT NULL columns in three steps: add nullable → backfill → modify not null (then recompile any trigger created earlier).

## Verification after every step

```sql
select name, short_name from ci_entities where name = '<ENTITY>';
select name, format, optional_flag from ci_attributes
where entity_reference = (select id from ci_entities where name = '<ENTITY>');
select name, alias from ci_table_definitions where name = '<TABLE>';
select name, datatype, null_indicator from ci_columns
where table_reference = (select id from ci_table_definitions where name = '<TABLE>');
select name, constraint_type from ci_constraints
where table_reference = (select id from ci_table_definitions where name = '<TABLE>');
select name, short_name from ci_general_modules where short_name = '<FORM>';
select name, select_flag, display_width from ci_data_bound_items
where module_unit_reference = (select id from ci_module_components
  where general_module_reference = (select id from ci_general_modules where short_name = '<FORM>'));
```
