-- Permanent change history for a Designer repository: log table + nightly job.
-- The repository only keeps the LAST change per element (date_changed/changed_by get
-- overwritten), so this captures a daily changelog: all users, full previous day,
-- with a compact property fingerprint per element. Idempotent (rerun of a day replaces it).
--
-- Install in a regular user schema on the repository DB. Note: roles are NOT active
-- inside stored procedures - the owner needs DIRECT grants on the CI views used below
-- (grant select on ci_entities, ci_attributes, ... , i$sdd_folder_members).
set serveroutput on size unlimited
set feedback on

create table repo_change_log (
   capture_date  date          not null,   -- the day this capture covers
   elem_type     varchar2(20)  not null,
   elem_name     varchar2(250) not null,
   properties    varchar2(400),            -- property fingerprint at capture time
   changed_by_usr varchar2(30),
   changed_on    date,
   inserted_on   date default sysdate not null
);

create index repo_change_log_i1 on repo_change_log (elem_name);
create index repo_change_log_i2 on repo_change_log (capture_date);

create or replace procedure p_capture_repo_changes(
   p_from date default trunc(sysdate) - 1,
   p_to   date default trunc(sysdate)
) is
-- Captures repository elements changed within [p_from, p_to) into repo_change_log.
-- Called by the nightly job; manual: exec p_capture_repo_changes(date '2026-08-17', date '2026-08-18')
begin
   delete from repo_change_log where capture_date = p_from;

   insert into repo_change_log (capture_date, elem_type, elem_name, properties, changed_by_usr, changed_on)
   select p_from, elem_type, elem_name, properties, changed_by_usr, changed_on from (
      select 'ENTITY' elem_type, e.name elem_name,
             'short=' || e.short_name properties,
             nvl(e.changed_by, e.created_by) changed_by_usr, nvl(e.date_changed, e.date_created) changed_on
      from ci_entities e
      union all
      select 'ATTRIBUTE', en.name || '.' || a.name,
             a.format || nvl2(a.maximum_length, '(' || a.maximum_length || ')', null) ||
                ' opt=' || a.optional_flag || ' seq=' || a.sequence_number,
             nvl(a.changed_by, a.created_by), nvl(a.date_changed, a.date_created)
      from ci_attributes a, ci_entities en
      where en.id = a.entity_reference
      union all
      select 'TABLE', t.name, 'alias=' || t.alias,
             nvl(t.changed_by, t.created_by), nvl(t.date_changed, t.date_created)
      from ci_table_definitions t
      union all
      select 'COLUMN', tb.name || '.' || c.name,
             c.datatype || nvl2(c.maximum_length, '(' || c.maximum_length ||
                nvl2(c.decimal_places, ',' || c.decimal_places, null) || ')', null) ||
                ' ' || c.null_indicator || ' seq=' || c.sequence_number || ' dom=' || nvl(d.name, '-'),
             nvl(c.changed_by, c.created_by), nvl(c.date_changed, c.date_created)
      from ci_columns c, ci_table_definitions tb, ci_domains d
      where tb.id = c.table_reference and d.id (+) = c.domain_reference
      union all
      select 'CONSTRAINT', tb.name || '.' || k.name, 'type=' || k.constraint_type,
             nvl(k.changed_by, k.created_by), nvl(k.date_changed, k.date_created)
      from ci_constraints k, ci_table_definitions tb
      where tb.id = k.table_reference
      union all
      select 'MAPPING TAB-ENT', tb.name, null,
             nvl(m.changed_by, m.created_by), nvl(m.date_changed, m.date_created)
      from ci_tables_entities m, ci_table_definitions tb
      where tb.id = m.table_reference
      union all
      select 'SEQUENCE', s.name, null,
             nvl(s.changed_by, s.created_by), nvl(s.date_changed, s.date_created)
      from ci_sequences s
      union all
      select 'DB TRIGGER', tr.name,
             tr.execute_time || ' ' || tr.trigger_level || ' I=' || tr.trigger_on_insert ||
                ' U=' || tr.trigger_on_update || ' enabled=' || tr.enabled_flag,
             nvl(tr.changed_by, tr.created_by), nvl(tr.date_changed, tr.date_created)
      from ci_database_triggers tr
      union all
      select 'PLSQL MODULE', pm.name, null,
             nvl(pm.changed_by, pm.created_by), nvl(pm.date_changed, pm.date_created)
      from ci_plsql_modules pm
      union all
      select 'MODULE (FORM)', gm.short_name || ' ' || gm.name, null,
             nvl(gm.changed_by, gm.created_by), nvl(gm.date_changed, gm.date_created)
      from ci_general_modules gm
      union all
      select 'COMPONENT', mc.name,
             'rows=' || mc.rows_displayed || ' I=' || mc.insert_flag || ' U=' || mc.update_flag ||
                ' D=' || mc.delete_flag || ' S=' || mc.select_flag,
             nvl(mc.changed_by, mc.created_by), nvl(mc.date_changed, mc.date_created)
      from ci_module_components mc
      union all
      select 'WINDOW', gm.short_name || '.' || w.name, 'w=' || w.req_width || ' h=' || w.req_height,
             nvl(w.changed_by, w.created_by), nvl(w.date_changed, w.date_created)
      from ci_windows w, ci_general_modules gm
      where gm.id = w.general_module_reference
      union all
      select 'INCLUSION MCN', gm.short_name, 'placement=' || i.req_placement,
             nvl(i.changed_by, i.created_by), nvl(i.date_changed, i.date_created)
      from ci_module_component_inclusions i, ci_general_modules gm
      where gm.id = i.general_module_reference
      union all
      select 'TABLE USAGE MTI', tb.name, 'usage=' || u.usage_type,
             nvl(u.changed_by, u.created_by), nvl(u.date_changed, u.date_created)
      from ci_module_detail_table_usages u, ci_table_definitions tb
      where tb.id = u.table_reference
      union all
      select 'ITEM', mc.name || '.' || it.name,
             'D=' || it.display_flag || ' I=' || it.insert_flag || ' U=' || it.update_flag ||
                ' S=' || it.select_flag || ' w=' || it.display_width || ' seq=' || it.usage_sequence,
             nvl(it.changed_by, it.created_by), nvl(it.date_changed, it.date_created)
      from ci_data_bound_items it, ci_module_components mc
      where mc.id = it.module_unit_reference
      union all
      select 'PREF SET USAGE', to_char(psu.cielement_reference), 'for=' || psu.preference_set_usage_for,
             nvl(psu.changed_by, psu.created_by), nvl(psu.date_changed, psu.date_created)
      from ci_preference_set_usages psu
      union all
      select 'FOLDER/SHARE', ap.name || ': ' || to_char(fm.member_object),
             'own=' || fm.ownership_flag,
             nvl(fm.changed_by, fm.created_by), nvl(fm.date_changed, fm.date_created)
      from <REPO_OWNER>.i$sdd_folder_members fm, ci_application_systems ap
      where ap.id = fm.folder_reference
   )
   where changed_on >= p_from and changed_on < p_to;

   commit;
end;
/

-- Nightly job at 03:00. dbms_scheduler.create_job needs the CREATE JOB privilege;
-- dbms_job works for a regular user:
declare
   n_job binary_integer;
begin
   dbms_job.submit(
      job       => n_job,
      what      => 'p_capture_repo_changes;',
      next_date => trunc(sysdate + 1) + 3/24,
      interval  => 'trunc(sysdate + 1) + 3/24');
   commit;
   dbms_output.put_line('dbms_job no. ' || n_job);
end;
/

-- Forensics a year later:
--   select * from repo_change_log where elem_name like '%<FORM>%' order by capture_date;

exit
