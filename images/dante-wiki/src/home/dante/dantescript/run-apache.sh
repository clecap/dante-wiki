#!/bin/bash

# This script generates those files and implements those settings for apache which depend on the suer specific configuraiton file

source /home/dante/dantescript/common-defs.sh

printf "*** THIS IS run-apache.sh\n\n"  


printf "\n*** run-apache.sh: Listing ${MOUNT}\n"
  ls -la ${MOUNT}
printf "DONE\n\n"

loadSecrets


export APACHE_SERVER_NAME=${MY_DOMAINNAME}

printf "*** run-apache.sh: Generating environment variable file for Apache..."
  sudo rm -f /etc/apache2/env-dante
  sudo rm -f /tmp/env-dante

  # the following variables are used inApache  site configuration file  dante-mediawiki.conf or included files
  # use echo for the \n
  echo "export APACHE_SERVER_NAME=\"${APACHE_SERVER_NAME}\"" >> /tmp/env-dante
  # used in additional-user.conf:
  echo "export APACHE_USE_PASSWORD=\"${APACHE_USE_PASSWORD}\"" >> /tmp/env-dante
  echo "export APACHE_AUTH_NAME=\"${APACHE_AUTH_NAME}\"" >> /tmp/env-dante
  echo "export APACHE_AUTH_USER=\"${APACHE_AUTH_USER}\"" >> /tmp/env-dante
  echo "export APACHE_SERVER_ADMINISTRATOR=\"${APACHE_SERVER_ADMINISTRATOR}\"" >> /tmp/env-dante

  echo "export USING_LDAP=\"${USING_LDAP}\"" >> /tmp/env-dante

  echo "export AuthLDAPURL=\"${AuthLDAPURL}\"" >> /tmp/env-dante
  echo "export AuthLDAPBindDN=\"${AuthLDAPBindDN}\"" >> /tmp/env-dante
  echo "export AuthLDAPBindPassword=\"${AuthLDAPBindPassword}\"" >> /tmp/env-dante
  echo "export LDAP_AUTHNAME=\"${LDAP_AUTHNAME}\"" >> /tmp/env-dante

  sudo mv /tmp/env-dante /etc/apache2/env-dante
  sudo chmod 600 /etc/apache2/env-dante
  sudo chown root:root /etc/apache2/env-dante
printf "DONE generating environment variable file for Apache\n"


trap 'failed "command failed: $BASH_COMMAND"' ERR

### Set Apache caching behaviour
sudo a2disconf cache.conf
sudo a2enconf no-cache.conf
sudo a2ensite dante-mediawiki.conf


### Enable LDAP
if [ "$USING_LDAP" = "true" ]; then
  printf "  ENABLING LDAP...\n"
    sudo a2enconf ldap-restrictions.conf
  printf "  DONE (enabling ldap)\n"
else
  printf "   DISABLING LDAP...\n"
    sudo a2disconf ldap-restrictions.conf
  printf "  DONE (disabling ldap)\n"
fi

### Generate the Apache password file /etc/apache2/.htdigest (debug user and, if enabled, APACHE_AUTH_USER)
setApacheAuthentication

### Enable PASSWORDS
if [ "$APACHE_USE_PASSWORD" = "true" ]; then
  printf "   ENABLING APACHE Passwords...\n"
    sudo a2enconf user-restrictions.conf
  printf "  DONE (enabling apache passwords)\n"
else
  printf "   DISABLING APACHE Passwords...\n"
    sudo a2disconf user-restrictions.conf
  printf "  DONE (disabling apache passwords)\n"
fi

## Enable https or http servicing
if [ "$HOST_PROTOCOL" = "http" ]; then
  printf "   ENABLING http...\n"
    sudo a2enconf http.conf
    sudo a2disconf https.conf
  printf "  DONE (enabling http)\n"
elif  [ "$HOST_PROTOCOL" = "https" ]; then
  printf "   ENABLING https...\n"
    sudo a2disconf http.conf
    sudo a2enconf https.conf
  printf "  DONE (enabling https)\n"
else
  printf "${ERROR} Incorrect value of HOST_PROTOCOL is ${HOST_PROTOCOL}\n ${RESET}"
fi

printf "*** run-apache.sh: Starting fpm...\n"
  sudo service php8.4-fpm start
printf "  DONE (starting fpm)\n"

printf "\n*** run-apache.sh: Listing apache includes...\n"
  sudo apachectl -D DUMP_INCLUDES
printf "DONE (listing apache includes)\n"

printf "\n*** run-apache.sh: Listing apache modules...\n"
  sudo apachectl -D DUMP_MODULES
printf "DONE (listing apache modules)\n"

printf "\n*** run-apache.sh: Testing configuration...\n"
  sudo apachectl configtest
printf "DONE (testing configuration)\n"

loadSecrets

# Apache runs in the background and this script stays alive, so that it can do cleanup work on docker stop. Chain of processes:
#   docker init (tini, init: true in compose) -> this script -> sudo -> apache2
# docker stop sends SIGTERM to tini, which forwards it to this script. The trap below does the cleanup work and then
# sends SIGTERM to sudo, which relays it to apache2, so Apache shuts down cleanly.
# Apache runs in the background and we "wait" for it: bash runs a trap only after the current foreground command has
# finished, but "wait" is interrupted by the signal immediately.
# Docker kills the container with SIGKILL after stop_grace_period (default 10s): cleanup plus Apache shutdown must fit into it.
# We do not use "apachectl -D FOREGROUND": apachectl starts apache2 as child without exec and would not pass the signal on.
# Instead we read /etc/apache2/envvars ourselves (as apachectl does); it also reads /etc/apache2/env-dante generated above.
# The runtime directories of envvars (APACHE_RUN_DIR, APACHE_LOCK_DIR) have already been created by apachectl configtest above.

cleanup()
{
  printf "\n*** run-apache.sh: received stop signal, doing cleanup work...\n"
  # ---- cleanup work goes here ----
  printf "DONE (cleanup work)\n"

  printf "*** run-apache.sh: stopping apache...\n"
    sudo kill -TERM "$APACHE_PID" 2>/dev/null      # SIGTERM to sudo, which relays it to apache2
    wait "$APACHE_PID"
  printf "DONE (stopping apache)\n"
  exit 0
}

printf "\n*** run-apache.sh: Starting apache in the background and waiting for it...\n"
trap - ERR
trap cleanup TERM INT
sudo /bin/bash -c '. /etc/apache2/envvars && exec /usr/sbin/apache2 -D FOREGROUND' &
APACHE_PID=$!
wait "$APACHE_PID"

# only reached if apache ended by itself (not by docker stop): pass on its exit status
APACHE_STATUS=$?
printf "${ERROR}*** run-apache.sh: apache ended by itself with exit status ${APACHE_STATUS}${RESET}\n"
exit "$APACHE_STATUS"