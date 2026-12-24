#!/bin/sh

PKGNAME=pantum
SUPPORTEDARCHES="x86_64 x86"
VERSION="$2"
DESCRIPTION="CUPS and SANE drivers for Pantum series printer and scanner"
DESCRIPTION_ru="Драйверы CUPS и SANE для принтеров и сканеров Pantum"
URL="https://www.pantum.ru/support/download/driver/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

# 1.1.99
#PKGURL="https://drivers.pantum.ru/userfiles/files/download/%E9%A9%B1%E5%8A%A8%E6%96%87%E4%BB%B6/2013/Pantum%20Ubuntu%20Driver%20V1_1_99-1.zip"

# all printer here
# 1.1.106
# PKGURL="https://www.pantum.ru/wp-content/uploads/2024/06/pantum-ubuntu-driver-v1_1_106.zip"

# 1.1.123
#PKGURL="https://www.pantum.ru/wp-content/uploads/2024/06/Pantum-Ubuntu-Driver-V1_1_123.zip"

# 1.1.167 (requires User-Agent, doesn't work with wget directly)
#PKGURL="https://drivers.pantum.com/userfiles/files/download/drive/2013/Pantum%20Linux%20Driver%20V1_1_167.zip"

# 1.1.175
# Despite the file name, the archive contains drivers for 300+ printer models.
PKGURL="https://www.pantum.ru/wp-content/uploads/2026/02/pantum-cm2800-series-ubuntu-driver-v1_1_175-1.zip"

#case $(epm print info -p) in
#    *)
#        PKGURL="https://drivers.pantum.ru/userfiles/files/download/drive/4020/linux%E5%85%B6%E4%BB%96%E7%B3%BB%E7%BB%9F%EF%BC%88ru%EF%BC%89/pantum-1_1_101-1_el8_x86_64.zip"
#        ;;
#    *)
#        #PKGURL="https://drivers.pantum.ru/userfiles/files/download/drive/4020/linux%E5%85%B6%E4%BB%96%E7%B3%BB%E7%BB%9F%EF%BC%88ru%EF%BC%89/pantum_1_1_101-1_amd64.zip"
#        ;;
#esac

install_pack_pkgurl

#PKGURL="https://drivers.pantum.ru/userfiles/files/download/%E9%A9%B1%E5%8A%A8%E6%96%87%E4%BB%B6/%E6%A0%87%E7%AD%BE%E6%9C%BA/Linux/linux_pantum.7z"

#epm pack --install $PKGNAME "$PKGURL"
