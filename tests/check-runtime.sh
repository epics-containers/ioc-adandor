#!/bin/bash

# Check the runtime assets that 'start.sh --test' generated, without starting
# the IOC: every command the generated st.cmd calls is registered in the IOC
# binary, and the expanded database loads without errors. Neither needs the
# devices to exist: no driver is configured and iocInit is not called.

RUNTIME=/epics/runtime
cd /epics/ioc || exit 1

# function-style commands in st.cmd, e.g. andorCCDConfig( or NDStatsConfigure(
commands=$(grep -o -E '^[A-Za-z_][A-Za-z0-9_]*\(' ${RUNTIME}/st.cmd | tr -d '(' | sort -u)

output=$({
    echo 'dbLoadDatabase "dbd/ioc.dbd"'
    echo 'ioc_registerRecordDeviceDriver pdbbase'
    for command in ${commands}; do echo "help ${command}"; done
    echo "dbLoadRecords \"${RUNTIME}/ioc.db\""
} | ./bin/${EPICS_HOST_ARCH}/ioc 2>&1 | sed 's/\x1b\[[0-9;]*m//g')

failed=0
# iocsh 'help' prints a usage line starting with the command name, or nothing
for command in ${commands}; do
    if ! grep -q -E "^${command}( |$)" <<< "${output}"; then
        echo "ERROR: ${command} is called in st.cmd but not registered in the IOC"
        failed=1
    fi
done
if grep -E 'ERROR|Failed to load' <<< "${output}"; then
    echo "ERROR: ${RUNTIME}/ioc.db does not load cleanly"
    failed=1
fi

if (( failed )); then
    echo "check-runtime: FAILED"
    exit 1
fi
echo "check-runtime: OK, $(wc -w <<< "${commands}") commands registered and ioc.db loaded"
