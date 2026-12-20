\set mon_pw `cat /run/secrets/sa_monitor_password`
CREATE ROLE sa_monitor LOGIN CONNECTION LIMIT 3 PASSWORD :'mon_pw';
GRANT pg_monitor TO sa_monitor;
