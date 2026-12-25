#!/bin/bash

set -e

SCRIPT="$(realpath -s $0)"
SCRIPTDIR="$(dirname $SCRIPT)"
cd "$SCRIPTDIR"

# let Kivy keep its hands off the root logger, replaces the manual patch of kivy/logger.py
export KIVY_LOG_MODE=PYTHON

if [ -x venv/bin/python3 ]; then
    exec venv/bin/python3 main.py
else
    exec python3 main.py
fi
