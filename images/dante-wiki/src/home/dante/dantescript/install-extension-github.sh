#!/bin/bash

source /home/dante/dantescript/common-defs.sh

# No set -e: errors are reported in bold red (reportError), but do not abort the caller
# (e.g. a Dockerfile RUN chained with &&). This script therefore always exits with 0.

printf "\n*** install-extension-github called at $1 $2 $3 $4 $5\n"

TOP_DIR=$1
URL=$2
NAME=$3
BRANCH=$4
KEEP=${5:-}   # if DEV: keep .git directory

rm -Rf ${TOP_DIR}/extensions/${NAME} || reportError "could not remove old ${TOP_DIR}/extensions/${NAME}"

if ! git clone --depth 1 ${URL} --branch ${BRANCH} ${TOP_DIR}/extensions/${NAME}; then
  # Do not inject wfLoadExtension for a missing extension: that would break every page of the wiki
  reportError "git clone of ${NAME} (branch ${BRANCH}) from ${URL} failed - extension ${NAME} NOT installed"
  rm -Rf ${TOP_DIR}/extensions/${NAME}
  exit 0
fi

# Removing .git to save on space, unless KEEP is DEV
if [ "$KEEP" = "DEV" ]; then
  printf "\n*** KEEP=DEV: keeping ${TOP_DIR}/extensions/${NAME}/.git\n"
else
  rm -Rf ${TOP_DIR}/extensions/${NAME}/.git || reportError "could not remove ${TOP_DIR}/extensions/${NAME}/.git"
fi

#  Injecting installation into DanteDynamicInstalls
if echo "wfLoadExtension( '${NAME}' );" >> ${TOP_DIR}/DanteDynamicInstalls.php; then
  printf "\n*** injected into DanteDynamicInstalls \n"
else
  reportError "could not inject ${NAME} into ${TOP_DIR}/DanteDynamicInstalls.php"
fi

exit 0
