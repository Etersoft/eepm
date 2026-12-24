#!/bin/sh

SUPPORTEDARCHES=''
DESCRIPTION="Remove all proprietary NVIDIA cards support"
DESCRIPTION_ru="Удалить всю поддержку проприетарных видеокарт NVIDIA"

. $(dirname $0)/common.sh

assure_root

[ "$(epm print info -s)" = "alt" ] || fatal "Only ALTLinux is supported"

epm remove $(epm qp ^nvidia_glx)
