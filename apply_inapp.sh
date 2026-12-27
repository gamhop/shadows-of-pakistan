#!/bin/sh
# install ki ijazat export settings mein jodta hai
if ! grep -q REQUEST_INSTALL_PACKAGES export_presets.cfg; then
  sed -i 's|^permissions/internet=true.*|&\npermissions/custom_permissions=PackedStringArray("android.permission.REQUEST_INSTALL_PACKAGES")|' export_presets.cfg
fi
grep -c REQUEST_INSTALL_PACKAGES export_presets.cfg
