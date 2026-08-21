-- Template: repository sequence + ID-filling trigger + audit trigger (PLM + DATABASE_TRIGGER).
-- Remember: matching PHYSICAL sequence + triggers must also be created on the DB
-- the form compiles/runs against.
set serveroutput on size unlimited
set feedback off

declare
   seq   ciosequence.data;
   plm   cioplsql_module.data;
   plm0  cioplsql_module.data;
   trg   ciodatabase_trigger.data;
   trg0  ciodatabase_trigger.data;
   col   ciocolumn.data;
   st    varchar2(10);
   wa    varchar2(2000);
   n_tab number;
   n_col number;
   n_out integer;
begin
   select id into n_tab from ci_table_definitions where name = '<TABLE_NAME>';
   select id into n_col from ci_columns where table_reference = n_tab and name = 'ID';

   jr_context.set_workarea('<WORKAREA>');
   cdapi.initialize('<APP>');
   cdapi.open_activity;

   -- repository sequence + bind to the ID column
   seq.v.name := '<SEQ_NAME>';  seq.i.name := true;
   ciosequence.ins(null, seq);
   col.v.sequence_reference := seq.v.id;  col.i.sequence_reference := true;
   ciocolumn.upd(n_col, col);
   dbms_output.put_line('Sequence = ' || seq.v.id);

   -- PLM holding the trigger body + the trigger element
   plm := plm0;
   plm.v.name        := '<TRG_ID_NAME>';  plm.i.name        := true;
   plm.v.short_name  := '<TRG_ID_NAME>';  plm.i.short_name  := true;
   plm.v.module_type := 'PLM';            plm.i.module_type := true;
   plm.v.purpose     := 'Fill ID from sequence';  plm.i.purpose := true;
   cioplsql_module.ins(null, plm);
   rmotext.writeall(plm.v.irid, 'CDIPLS', 'PLM',
      'begin' || chr(10) ||
      '   if :new.id is null then' || chr(10) ||
      '      :new.id := <seq_name>.nextval;' || chr(10) ||   -- 11g+; use select into on 10g targets
      '   end if;' || chr(10) ||
      'end;', 32767, n_out);

   trg := trg0;
   trg.v.name                       := '<TRG_ID_NAME>';  trg.i.name                       := true;
   trg.v.purpose                    := 'Fill ID';        trg.i.purpose                    := true;  -- NOT NULL!
   trg.v.table_definition_reference := n_tab;            trg.i.table_definition_reference := true;
   trg.v.plsql_module_reference     := plm.v.id;         trg.i.plsql_module_reference     := true;
   trg.v.execute_time               := 'BEFORE';         trg.i.execute_time               := true;
   trg.v.trigger_level              := 'ROW';            trg.i.trigger_level              := true;
   trg.v.trigger_on_insert          := 'Y';              trg.i.trigger_on_insert          := true;
   trg.v.enabled_flag               := 'Y';              trg.i.enabled_flag               := true;
   ciodatabase_trigger.ins(null, trg);
   dbms_output.put_line('Trigger = ' || trg.v.id);

   -- audit trigger: same pattern, trigger_on_update := 'Y' as well, body sets
   -- created/updated user+timestamp columns per your site's convention.

   cdapi.validate_activity(st, wa);
   dbms_output.put_line('validate = ' || st || ', warnings = ' || nvl(wa, 'none'));
   if st = 'Y' then
      cdapi.close_activity(st);
      if st = 'Y' then commit; dbms_output.put_line('COMMIT done.');
      else cdapi.abort_activity; end if;
   else
      while cdapi.stacksize > 0 loop
         dbms_output.put_line('VIOLATION: ' || cdapi.pop_instantiated_message);
      end loop;
      cdapi.abort_activity;
   end if;
exception
   when others then
      dbms_output.put_line('ERROR: ' || sqlerrm);
      while cdapi.stacksize > 0 loop
         dbms_output.put_line('MSG: ' || cdapi.pop_instantiated_message);
      end loop;
      cdapi.abort_activity;
end;
/

exit
