-- A mobile number is how a person signs in, so only a 10 digit Indian mobile number is accepted.
alter table profiles add constraint profiles_mobile_number_check check (mobile_number ~ '^[6-9][0-9]{9}$');
