# =====================================================================
# HEDEF SUNUCU: Bilerek zayif yapilandirilmis Apache (sadece yerel lab)
# =====================================================================
# Dockerfile, bir "imaj"in tarifidir: hangi temel sistemden baslanacak,
# ustune hangi degisiklikler yapilacak. "docker build" bu tarifi okur
# ve calistirilabilir bir imaj uretir.

# 1) Temel imaj: Apache'nin resmi Docker imaji (surum 2.4).
#    Neden? Apache'yi elle kurmakla ugrasmayiz; herkes ayni surumu
#    kullandigi icin sonuclar tekrarlanabilir olur.
FROM httpd:2.4

# Bu imajda calisma klasoru /usr/local/apache2 oldugu icin asagidaki
# "conf/..." ve "htdocs/..." yollari bu klasore goredir.

# 2) mod_headers modulunu ac.
#    Neden? Duzeltme adiminda eksik guvenlik basliklarini (X-Frame-Options
#    vb.) "Header" direktifiyle ekleyecegiz; bu direktif bu modulden gelir.
#    Satir zaten aciksa sed hicbir sey degistirmez (zarari yok).
RUN sed -i 's/^#\(LoadModule headers_module\)/\1/' conf/httpd.conf

# 3) Ana ayar dosyasinin sonuna kendi ayar klasorumuzu dahil et.
#    Neden? Ayarlarimizi imajin icine gommek yerine disaridan
#    (apache-ayar/ klasorunden) baglayacagiz. Boylece lab.conf'u
#    bilgisayarinda duzenleyip imaji yeniden kurmadan sunucuya
#    yukleyebilirsin; gercek bir sistem yoneticisinin is akisi budur.
RUN echo 'Include conf/lab/*.conf' >> conf/httpd.conf

# 4) Web kokune "unutulmus" bir yedek dosya birak.
#    Neden? Gercek hayatta en sik gorulen hatalardan biri budur.
#    Dizin listeleme acik oldugunda Nikto bunu bulabilmeli.
#    Icinde gercek bir sir YOK, sadece test metni var.
RUN mkdir htdocs/yedek \
 && echo 'eski ayar dosyasi (test)' > htdocs/yedek/site.conf.bak
