ALTER TABLE rumo.cycle_commands ADD COLUMN invite_salt bytea CHECK(octet_length(invite_salt)=32);
