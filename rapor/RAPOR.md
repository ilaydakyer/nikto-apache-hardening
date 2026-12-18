# Nikto ile Apache Web Sunucusu Yapılandırma Denetimi ve Sıkılaştırma

**Hazırlayan:** _Ad Soyad_
**Ders:** _Ders adı / kodu_
**Tarih:** 18.12.2026

---

## Özet

Bu çalışmada yerel bir Docker ortamında Apache 2.4.72 web sunucusu kurulmuş, sunucuya yaygın olarak karşılaşılan altı yapılandırma hatası bilinçli olarak eklenmiş ve sunucu Nikto 2.6.1 ile taranmıştır. Nikto bu hatalardan dördünü raporlamış, dizin listeleme ile hata sayfası imzasını ayrı bulgu olarak raporlamamıştır. Bulguların tamamı curl ile elle doğrulanmış ve her biri yapılandırma dosyasındaki ilgili satıra kadar izlenmiştir. Gerekli düzeltmeler yapıldıktan sonra tekrarlanan taramada Nikto'nun raporladığı bulgu sayısı 10'dan 3'e inmiştir. Geriye kalan üç bulgu incelenmiş; ikisinin bilgilendirme amaçlı olduğu, birinin (HSTS) ise yalnızca HTTP kullanan bu test ortamında uygulanamayacağı görülmüştür. Deney, proje dosyaları temiz bir klasöre kopyalanıp imaj önbelleksiz olarak yeniden oluşturularak tekrarlanmış ve aynı sonuçlar elde edilmiştir.

---

## 1. Giriş

Web sunucuları kurulumdan sonra çoğu zaman varsayılan ayarlarla ya da test sırasında açılıp sonra unutulan özelliklerle çalışmaya devam eder. Sürüm bilgisini gönderen başlıklar, durum sayfaları, dizin listeleme ve TRACE gibi HTTP metotları sitenin çalışması için gerekli değildir, ancak bir saldırganın keşif aşamasında işine yarar. Bu çalışmanın amacı, bu tür gereksiz özellikleri otomatik bir tarayıcı ile tespit etmek, bulguları elle doğrulamak ve sunucu yapılandırmasını düzelterek sonucu ölçmektir.

Çalışma tamamen yerel bir test ortamında yapılmıştır. Nikto kısa sürede binlerce istek gönderen ve sunucu kayıtlarında açıkça görünen bir araçtır. Sahibinin izni olmadan herhangi bir sisteme karşı kullanılması yasal değildir.

---

## 2. Test Ortamı

Hedef sunucu ve tarayıcı, ana makineden yalıtılmış `hardening-lab` adlı bir Docker ağına bağlanmıştır. Nikto hedefe bu ağ üzerinden konteyner adıyla (`http://hardening-hedef`) erişmektedir. Elle yapılan kontroller ise Windows üzerinden `localhost:8081` adresine istek gönderilerek yapılmıştır. Ana makinede 8080 portu başka bir uygulama tarafından kullanıldığından sunucu 8081 portuna yönlendirilmiştir.

```
Windows (ana makine)
   |
   |  curl -> localhost:8081
   v
+--------------------- Docker ağı: hardening-lab ---------------------+
|                                                                     |
|   nikto (172.21.0.3)  --- http://hardening-hedef:80 --->  apache    |
|                                                       (172.21.0.2)  |
+---------------------------------------------------------------------+
```
*Şekil 1. Test ortamının yapısı*

*Tablo 1. Kullanılan yazılımlar*

| Bileşen | Sürüm |
|---|---|
| İşletim sistemi | Windows 11 |
| Docker Engine | 29.10.2 |
| Web sunucusu | Apache httpd 2.4.72 (`httpd:2.4` resmî imajı) |
| Tarayıcı | Nikto 2.6.1 |
| HTTP istemcisi | curl 8.23.0 |

Apache'nin kendi ayar dosyası (`httpd.conf`) değiştirilmemiş, yalnızca sonuna `Include conf/lab/*.conf` satırı eklenmiştir. Çalışmada değiştirilen ayarların tamamı `apache-ayar/lab.conf` dosyasındadır. Bu klasör konteynere dışarıdan bağlandığı için ayar değişikliği imajı yeniden oluşturmadan sunucuya yüklenebilmektedir.

---

## 3. Yöntem

### 3.1 Zayıf yapılandırmanın hazırlanması

Tarayıcının neyi bulup neyi kaçırdığını değerlendirebilmek için hatalar sunucuya bilinçli olarak eklenmiştir (Tablo 2). Dizin listelemenin etkisinin görülebilmesi için web kökünde `index.html` içermeyen `yedek/` adlı bir klasör oluşturulmuş ve içine `site.conf.bak` adlı bir test dosyası bırakılmıştır. Gerçek sistemlerde bu tür dosyalar, bir ayar dosyası düzenlenmeden önce alınan ve sonra silinmesi unutulan kopyalardır.

*Tablo 2. Laboratuvara eklenen yapılandırma hataları (`rapor/lab.conf.zayif`)*

| No | Hata | İlgili ayar | Satır |
|---|---|---|---|
| Z1 | Server başlığında tam sürüm ve işletim sistemi | `ServerTokens Full` | 15 |
| Z2 | Hata sayfalarında sunucu imzası | `ServerSignature On` | 20 |
| Z3 | TRACE metodu açık | `TraceEnable On` | 25 |
| Z4 | Dizin listeleme açık, web kökünde yedek dosya | `Options Indexes FollowSymLinks` | 31 |
| Z5 | `/server-status` sayfası herkese açık | `<Location "/server-status">`, `Require all granted` | 38-40 |
| Z6 | Güvenlik başlıkları tanımlı değil | `Header` direktifi yok | - |

### 3.2 Tarama

Tarama aşağıdaki komutla yapılmıştır:

```
docker run --rm --network hardening-lab -v "${PWD}/rapor:/rapor" nikto \
    -h http://hardening-hedef -Tuning 123b -ask no -o /rapor/once.htm -Format htm
```

Çalışmanın konusu yapılandırma denetimi olduğu için `-Tuning` parametresiyle yalnızca ilgili test grupları seçilmiştir: ilginç dosyalar (1), yanlış yapılandırma ve varsayılan dosyalar (2), bilgi sızıntısı (3) ve yazılım tanıma (b). Enjeksiyon ve komut çalıştırma gibi saldırı testleri ile hizmet engelleme (6) testleri kapsam dışında bırakılmıştır. `-ask no` parametresi, Nikto'nun güncelleme sorusu sorarak konteyner içinde beklemesini önlemek için eklenmiştir.

### 3.3 Elle doğrulama

Nikto'nun raporladığı her bulgu ve tarayıcının raporlamadığı iki hata, curl ile doğrudan sunucuya istek gönderilerek kontrol edilmiştir. Her bulgu için sunucu içindeki ayar dosyasında ilgili satır `grep` ile bulunmuştur. Düzeltmeden önce ve sonra aynı komutlar kullanılmış, çıktılar `rapor/dogrulama-once.txt` ve `rapor/dogrulama-sonra.txt` dosyalarına kaydedilmiştir.

---

## 4. Bulgular

İlk tarama 3 saniye sürmüş, Nikto 4081 istek göndermiş ve 10 bulgu raporlamıştır (`rapor/once.htm`). Tablo 3'te bu bulgular laboratuvara eklenen hatalarla eşleştirilmiştir.

*Tablo 3. Nikto bulgularının eklenen hatalarla karşılaştırılması*

| No | Nikto raporladı mı? | Nikto çıktısı |
|---|---|---|
| Z1 | Evet | `Server: Apache/2.4.72 (Unix)` |
| Z2 | Hayır | - |
| Z3 | Evet | `[000434] HTTP TRACE method is active ... vulnerable to XST` |
| Z4 | Hayır | - |
| Z5 | Evet | `[001406] The mod_status module reveals Apache information` |
| Z6 | Evet | `[013587] Suggested security header missing: ...` (5 ayrı başlık) |

Elle yapılan kontrollerin sonuçları aşağıda özetlenmiştir.

**Z1 - Sürüm bilgisi.** `curl -I` ile alınan cevapta `Server: Apache/2.4.72 (Unix)` başlığı görülmüştür. Bu bilgi, saldırganın doğrudan bu sürüme ait bilinen açıkları araştırmasına imkân verir.

**Z2 - Hata sayfası imzası.** Var olmayan bir adres istendiğinde dönen 404 sayfasının altında `Apache/2.4.72 (Unix) Server at localhost Port 8081` satırı bulunmaktadır. Nikto bu durumu ayrı bir bulgu olarak raporlamamıştır. Bunun nedeni, aynı sürüm bilgisini `Server` başlığından zaten elde etmiş olmasıdır. Ancak bu iki bilgi iki ayrı ayardan gelmektedir. `ServerTokens` düzeltilip `ServerSignature` açık bırakılırsa sürüm bilgisi hata sayfalarından sızmaya devam eder.

**Z3 - TRACE.** İsteğe `X-Gizli-Test` adlı özel bir başlık eklenerek TRACE isteği gönderilmiştir. Sunucu `200 OK` ile cevap vermiş ve gönderilen isteği bu başlık dahil olduğu gibi geri döndürmüştür. Tarayıcının isteğe eklediği çerezler de bu şekilde yansıtılacağından metot Cross-Site Tracing (XST) saldırılarına zemin hazırlar [5]. Normal bir web sitesinde bu metodun bir kullanımı yoktur.

**Z4 - Dizin listeleme.** `/yedek/` adresi "Index of /yedek" başlıklı bir liste döndürmüş, listede `site.conf.bak` dosyası görülmüş ve dosya düz metin olarak okunabilmiştir. Apache `.bak` uzantısını çalıştırılacak bir dosya olarak tanımadığından, örneğin bir `config.php.bak` dosyası veritabanı bilgileriyle birlikte okunabilir hâle gelir.

Nikto bu klasörü bulamamıştır. Nikto'nun test veritabanı (`databases/db_tests`, 7288 kayıt) incelendiğinde "yedek" ifadesinin hiçbir kayıtta geçmediği görülmüştür. Nikto `/backup/`, `/old/` gibi yaygın İngilizce yolları denemekte, veritabanında olmayan yolları ise tahmin etmemektedir.

**Z5 - Durum sayfası.** `/server-status` sayfası sunucu sürümünü, derleme tarihini, çalışma süresini ve o anda işlenen istekleri göstermektedir. Tarama sırasında alınan çıktıda Nikto konteynerinin IP adresi (172.21.0.3) ve istediği adresler de görülmüştür. Sayfa bu hâliyle diğer ziyaretçilerin IP adreslerini ve eriştikleri adresleri herkese açmaktadır.

**Z6 - Güvenlik başlıkları.** Sunucu cevabında `X-Content-Type-Options`, `Content-Security-Policy`, `Referrer-Policy` ve `Permissions-Policy` başlıkları bulunmamaktadır. Bu bulgu yanlış bir ayardan değil, yapılmamış bir ayardan kaynaklanmaktadır.

Sonuç olarak altı hatanın altısı da elle doğrulanmıştır. Nikto bunlardan dördünü raporlamıştır.

---

## 5. Uygulanan Düzeltmeler

Düzeltmelerde kullanılmayan bir özelliği gizlemek yerine tamamen kapatmak tercih edilmiştir. Yapılan değişiklikler Tablo 4'te verilmiştir. Sıkılaştırılmış yapılandırmanın tamamı `apache-ayar/lab.conf` dosyasındadır.

*Tablo 4. Yapılandırma değişiklikleri*

| No | Önceki ayar | Yeni ayar |
|---|---|---|
| Z1 | `ServerTokens Full` | `ServerTokens Prod` |
| Z2 | `ServerSignature On` | `ServerSignature Off` |
| Z3 | `TraceEnable On` | `TraceEnable Off` |
| Z4 | `Options Indexes FollowSymLinks` | `Options -Indexes` |
| Z4 | `yedek/site.conf.bak` mevcut | Klasör silindi; `.bak`, `.old`, `.orig`, `.swp`, `.tmp`, `.conf` uzantıları `FilesMatch` ile erişime kapatıldı |
| Z5 | `/server-status` herkese açık | `<Location>` bloğu kaldırıldı |
| Z6 | Başlık yok | Dört başlık eklendi (aşağıda) |

Bazı değişikliklerin gerekçesi:

- `Options -Indexes` yazımı, ana `httpd.conf` dosyasında aynı klasör için açılmış olan `Indexes` seçeneğini geri almak için kullanılmıştır. `lab.conf` ana dosyadan sonra okunduğu için bu ayar öncekinin üzerine yazılır.
- Yedek dosyanın silinmesi asıl düzeltmedir. `FilesMatch` kuralı ise ileride benzer bir dosya bırakılırsa, dosya adını tahmin eden birinin onu doğrudan istemesini engellemek için eklenmiştir.
- `/server-status` bu sunucuda izleme amacıyla kullanılmadığı için yalnızca erişimi kısıtlanmamış, tamamen kaldırılmıştır. İzleme gerekseydi `Require ip 127.0.0.1` ile sayfa yalnızca sunucunun kendisine açılabilirdi.
- Clickjacking koruması için eskimiş `X-Frame-Options` başlığı yerine `Content-Security-Policy` içindeki `frame-ancestors 'none'` kullanılmıştır. Nikto da ilk taramada bu yönde bir uyarı vermiştir.
- HSTS (`Strict-Transport-Security`) eklenmemiştir. Bu başlık yalnızca HTTPS üzerinden anlamlıdır, test sunucusu ise HTTP kullanmaktadır.

Eklenen başlıklar:

```apache
Header always set X-Content-Type-Options "nosniff"
Header always set Content-Security-Policy "default-src 'self'; frame-ancestors 'none'"
Header always set Referrer-Policy "no-referrer"
Header always set Permissions-Policy "camera=(), microphone=(), geolocation=()"
```

`always` anahtar sözcüğü, başlıkların 403, 404 ve 405 gibi hata cevaplarına da eklenmesini sağlar.

Yeni yapılandırma önce `httpd -t` ile denetlenmiş (`Syntax OK`), ardından `httpd -k graceful` ile yüklenmiştir. Bu yöntemle sunucu yeniden başlatılmamış ve açık bağlantılar kesilmemiştir. Konteynerin çalışma süresinin işlemden sonra da kesintisiz devam etmesi bunu doğrulamaktadır.

---

## 6. Düzeltme Sonrası Ölçümler

İkinci tarama 4 saniye sürmüş, 4161 istek gönderilmiş ve 3 bulgu raporlanmıştır (`rapor/sonra.htm`). Nikto artık sunucunun işletim sistemini belirleyememiş, platform alanını `Unknown` olarak raporlamıştır.

*Tablo 5. Nikto sonuçlarının karşılaştırılması*

| | Önce | Sonra |
|---|---|---|
| Gönderilen istek | 4081 | 4161 |
| Raporlanan bulgu | 10 | 3 |
| `Server` başlığı | `Apache/2.4.72 (Unix)` | `Apache` |
| Platform | `Linux/Unix` | `Unknown` |
| İzin verilen metotlar | `GET, POST, OPTIONS, HEAD, TRACE` | `HEAD, GET, POST, OPTIONS` |

Kalan üç bulgu tek tek incelenmiştir:

1. `Allowed HTTP Methods: HEAD, GET, POST, OPTIONS` bilgilendirme amaçlıdır. Listede TRACE'in bulunmaması yapılan düzeltmeyi göstermektedir.
2. `strict-transport-security` eksikliği bu ortam için geçerli değildir (bkz. Bölüm 5).
3. `X-Frame-Options header is deprecated` bilgilendirme amaçlı bir nottur. Önerilen `frame-ancestors` yönergesi zaten uygulanmıştır.

*Tablo 6. Elle doğrulama sonuçları*

| No | Kontrol | Önce | Sonra |
|---|---|---|---|
| Z1 | `Server` başlığı | `Apache/2.4.72 (Unix)` | `Apache` |
| Z2 | 404 sayfası imzası | Var | Yok |
| Z3 | `TRACE /` | 200, istek yansıtıldı | 405 Method Not Allowed |
| Z4 | `index.html` içermeyen klasör | 200, dosya listesi | 403 Forbidden |
| Z4 | `*.bak` dosyası | Okunabiliyor | 403 Forbidden |
| Z5 | `/server-status` | 200 | 404 Not Found |
| Z6 | Güvenlik başlıkları | 0 | 4 (hata cevaplarında da) |
| - | Ana sayfa | 200 | 200 |

Dizin listeleme kontrolünde dikkat edilmesi gereken bir nokta vardır. Düzeltmeden sonra `/yedek/` adresi 404 döndürmüştür, ancak bu sonuç klasör silindiği için alınmıştır ve `-Indexes` ayarının çalıştığını göstermez. Ayarı doğru şekilde test etmek için sunucuda `index.html` içermeyen geçici bir klasör (`bos-klasor/`) oluşturulmuş, bu adresten 403 cevabı alınmış ve klasör ardından silinmiştir. 403 cevabı klasörün var olduğunu ancak içeriğinin listelenmediğini, yani ayarın çalıştığını göstermektedir.

Ana sayfanın düzeltmeden sonra da 200 döndürmesi, yapılan değişikliklerin sitenin normal işleyişini etkilemediğini göstermektedir.

### 6.1 Tekrarlanabilirlik

Sonuçların yalnızca çalışılan ortama bağlı olmadığını görmek için proje dosyaları boş bir klasöre kopyalanmış, hedef imaj `--no-cache` ile yeniden oluşturulmuş ve farklı bir ağ ve port (8082) kullanılarak deney baştan sona tekrarlanmıştır. Zayıf yapılandırmada 4081 istek ve 10 bulgu, sıkılaştırılmış yapılandırmada 4161 istek ve 3 bulgu elde edilmiştir. Bu değerler ilk çalışmayla aynıdır.

---

## 7. Tartışma

**Otomatik taramanın sınırları.** Nikto, eklenen altı hatanın dördünü raporlamıştır. Raporlanmayan iki hatadan biri (dizin listeleme) tarayıcının veritabanında olmayan bir klasör adından, diğeri (hata sayfası imzası) aynı bilginin başka bir kaynaktan zaten alınmış olmasından kaynaklanmaktadır. Bu durum, tarayıcı sonucunun "sistemde sorun yok" değil, "tarayıcının bildiği sorunlar bulunamadı" şeklinde okunması gerektiğini göstermektedir. Özellikle kuruma veya dile özgü dosya ve klasör adları otomatik araçlarla gözden kaçabilir.

**Bulguların bağlama göre değerlendirilmesi.** Nikto'nun HSTS önerisi bu ortamda uygulanmamıştır. Tarayıcı çıktısındaki her önerinin uygulanması doğru değildir. Önerinin hedef sistemde bir anlamı olup olmadığı ayrıca değerlendirilmelidir.

**Tarayıcının iz bırakması.** İlk tarama sırasında sunucu kayıtlarına yaklaşık 4000 satır yazılmış ve isteklerin bir kısmında "nikto" ifadesi açıkça görülmüştür. Bu tür bir taramanın, kayıtları izlenen bir sistemde hemen fark edileceği açıktır.

**Kalan riskler.** Yapılan düzeltmeler bazı konuları tamamen kapatmamaktadır:

- `Server` başlığında ürün adı ("Apache") hâlâ gönderilmektedir. Apache'nin kendi ayarlarıyla bu başlık tamamen kaldırılamaz, bunun için `mod_security` gibi ek bir modül gerekir.
- `/server-status` sayfası kaldırılmış olsa da `mod_status` modülü hâlâ yüklenmektedir. Kullanılmadığı için `httpd.conf` içinde devre dışı bırakılması daha doğru olur.
- Sunucu HTTPS kullanmamaktadır. Gerçek bir sistemde önce TLS yapılandırılmalı, ardından HSTS eklenmelidir.
- Yedek dosya yalnızca çalışan konteynerden silinmiştir. Dockerfile bu dosyayı oluşturmaya devam ettiği için konteyner yeniden oluşturulduğunda dosya geri gelir. Bu durum, deneyin başlangıç koşullarının tekrar elde edilebilmesi için bilinçli olarak bırakılmıştır.

---

## 8. Karşılaşılan Sorunlar

- **İmaj indirme hatası.** `httpd:2.4` imajı indirilirken bağlantı iki kez `EOF` hatasıyla kesilmiştir. Docker kayıt sunucularına erişim olduğu doğrulandıktan sonra Docker Engine ayarlarına `"max-concurrent-downloads": 1` eklenmiş ve katmanlar sırayla indirilerek sorun giderilmiştir.
- **Port çakışması.** 8080 portu ana makinede başka bir konteyner tarafından kullanıldığı için hedef sunucu 8081 portuna yönlendirilmiştir.
- **Antivirüs engeli.** Nikto'nun kaynak kodu klonlandığında Windows Defender `nikto.pl` dosyasını istenmeyen yazılım olarak işaretleyip engellemiştir. Güvenlik tarayıcıları kötüye kullanılabildiği için antivirüsler tarafından bu şekilde sınıflandırılabilmektedir. Dosya Defender üzerinden geri yüklenerek imaj oluşturulmuştur.
- **Konteynerin durması.** Docker Desktop yeniden başladığında hedef konteyner de durmuş ve Nikto hedef adını çözümleyememiştir (`bad address`). Konteyner `docker start` ile yeniden başlatılmıştır.

---

## 9. Sonuç

Bu çalışmada bilinçli olarak zayıf bırakılan bir Apache sunucusunda altı yapılandırma hatası tespit edilmiş, doğrulanmış ve düzeltilmiştir. Nikto bu hatalardan dördünü raporlamış, kalan ikisi elle yapılan kontrollerle bulunmuştur. Düzeltmelerden sonra Nikto bulgu sayısı 10'dan 3'e inmiş, kalan bulguların bir risk oluşturmadığı gösterilmiştir. Elle yapılan kontrollerde altı hatanın tamamının kapandığı ve sitenin çalışmaya devam ettiği görülmüştür. Deney temiz bir ortamda tekrarlandığında aynı sonuçlar elde edilmiştir.

Çalışma, otomatik tarayıcıların bir denetimin başlangıç noktası olarak yararlı olduğunu, ancak elle doğrulama ve yapılandırmanın doğrudan incelenmesi olmadan yeterli olmadığını göstermiştir. Yapılandırma değişikliklerinin önce sözdizimi denetiminden geçirilmesi ve kesinti oluşturmadan uygulanması da en az düzeltmenin kendisi kadar önemlidir.

---

## Ekler

| Dosya | İçerik |
|---|---|
| `Dockerfile` | Hedef sunucunun imaj tanımı |
| `rapor/lab.conf.zayif` | Düzeltme öncesi yapılandırma |
| `apache-ayar/lab.conf` | Sıkılaştırılmış yapılandırma |
| `rapor/once.htm` | Nikto raporu, düzeltme öncesi |
| `rapor/sonra.htm` | Nikto raporu, düzeltme sonrası |
| `rapor/dogrulama-once.txt` | Elle doğrulama çıktıları, düzeltme öncesi |
| `rapor/dogrulama-sonra.txt` | Elle doğrulama çıktıları, düzeltme sonrası |

## Kaynaklar

[1] Apache Software Foundation, "Apache Core Features", Apache HTTP Server 2.4 Documentation. https://httpd.apache.org/docs/2.4/mod/core.html

[2] Apache Software Foundation, "Apache Module mod_status". https://httpd.apache.org/docs/2.4/mod/mod_status.html

[3] Apache Software Foundation, "Apache Module mod_headers". https://httpd.apache.org/docs/2.4/mod/mod_headers.html

[4] C. Sullo, D. Lodge, "Nikto Web Server Scanner". https://github.com/sullo/nikto

[5] OWASP, "Cross Site Tracing". https://owasp.org/www-community/attacks/Cross_Site_Tracing

[6] Mozilla, "HTTP headers", MDN Web Docs. https://developer.mozilla.org/en-US/docs/Web/HTTP/Headers
