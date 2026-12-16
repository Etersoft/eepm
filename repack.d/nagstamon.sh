#!/bin/sh

BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common-python.sh

fix_python_path

# Nagstamon tries Qt 6 first and imports Qt 5 only as a fallback.
if [ "$(epm print info -s)" = "alt" ] ; then
    add_requires 'python3(PyQt6)' 'python3(PyQt6.QtWebEngineWidgets)' 'python3(bs4)' \
        'python3(lxml)' 'python3(packaging)' 'python3(requests)' 'python3(requests_kerberos)' \
        'python3(psutil)' 'python3(keyring)' 'python3(ewmh)' 'python3(arrow)' 'python3(tzlocal)' \
        'python3(cryptography)' 'python3(dateutil)' 'python3(sqlite3)' 'python3(dbus)' 'python3(secretstorage)'
else
    add_python_requires
fi
