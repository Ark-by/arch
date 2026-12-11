#!/usr/bin/env bash
# Explicit packages + repo/AUR metadata for PackagesPage.qml.
#
# Format:
#   name \t version \t install date \t size \t required by \t reason \t description
#   @@FOREIGN@@
#   aur-package-name
#   @@REPOS@@
#   repo-package-name \t repo

export LC_ALL=C

pacman -Qei | awk -F': ' '
function emit() {
    if (n != "") {
        gsub(/\t/, " ", desc)
        gsub(/\t/, " ", rby)
        gsub(/\t/, " ", reason)
        print n "\t" v "\t" d "\t" s "\t" rby "\t" reason "\t" desc
        n = ""
    }
}
/^Name/            { n = $2; v = ""; d = ""; s = ""; rby = ""; reason = ""; desc = "" }
/^Version/         { v = $2 }
/^Description/     { desc = $2 }
/^Required By/     { rby = $2 }
/^Installed Size/  { s = $2 }
/^Install Date/    { d = $2 }
/^Install Reason/  { reason = $2 }
/^$/               { emit() }
END                { emit() }
'

printf '@@FOREIGN@@\n'
pacman -Qmq || true

printf '@@REPOS@@\n'
pacman -Si $(pacman -Qeq) 2>/dev/null | awk -F': ' '
/^Repository/ { repo = $2 }
/^Name/       { if (repo != "") print $2 "\t" repo }
' || true
