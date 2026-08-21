-- Template: entity + attributes via CDAPI. Replace <PLACEHOLDERS>, run with sqlplus.
set serveroutput on size unlimited
set feedback off

declare
   ent  cioentity.data;
   att  cioattribute.data;
   att0 cioattribute.data;   -- pristine record for resets between inserts
   st   varchar2(10);
   wa   varchar2(2000);
begin
   jr_context.set_workarea('<WORKAREA>');
   cdapi.initialize('<APP>');
   cdapi.open_activity;

   ent.v.name       := '<ENTITY NAME>';   ent.i.name       := true;
   ent.v.short_name := '<SHORT>';         ent.i.short_name := true;
   ent.v.plural     := '<ENTITY NAME>';   ent.i.plural     := true;
   cioentity.ins(null, ent);
   dbms_output.put_line('Entity ID = ' || ent.v.id);

   -- one attribute; copy this block (incl. the reset!) per attribute
   att := att0;
   att.v.entity_reference := ent.v.id;   att.i.entity_reference := true;
   att.v.name             := '<ATTR>';   att.i.name             := true;
   att.v.format           := 'NUMBER';   att.i.format           := true;   -- NUMBER/VARCHAR2/DATE
   att.v.maximum_length   := 3;          att.i.maximum_length   := true;   -- omit for DATE
   att.v.optional_flag    := 'N';        att.i.optional_flag    := true;
   att.v.sequence_number  := 10;         att.i.sequence_number  := true;
   -- att.v.domain_reference := <DOMAIN_ID>; att.i.domain_reference := true;  -- site standard
   cioattribute.ins(null, att);
   dbms_output.put_line('Attribute ' || att.v.name || ' = ' || att.v.id);

   cdapi.validate_activity(st, wa);
   dbms_output.put_line('validate = ' || st || ', warnings = ' || nvl(wa, 'none'));
   if st = 'Y' then
      cdapi.close_activity(st);
      dbms_output.put_line('close = ' || st);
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
