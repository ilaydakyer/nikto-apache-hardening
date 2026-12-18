# nikto-apache-hardening

Bilinçli olarak zayıf yapılandırılmış bir Apache sunucusunu Nikto ile tarayıp bulguları elle doğrulayan ve yapılandırmayı sıkılaştıran bir laboratuvar çalışması. Ayrıntılı açıklama ve sonuçlar [rapor/RAPOR.md](rapor/RAPOR.md) dosyasındadır.

> Bu proje yalnızca yerel test ortamı içindir. Nikto'yu izniniz olmayan sistemlere karşı çalıştırmayın.

## Sonuç

| | Önce | Sonra |
|---|---|---|
| Nikto bulgu sayısı | 10 | 3 |
| `Server` başlığı | `Apache/2.4.72 (Unix)` | `Apache` |
| `TRACE /` | 200 | 405 |
| Dizin listeleme | Açık | 403 |
| `/server-status` | 200 | 404 |
| Güvenlik başlıkları | 0 | 4 |

Kalan üç Nikto bulgusunun değerlendirmesi raporun 6. bölümündedir.

## Dosyalar

```
Dockerfile               hedef sunucu imajı (httpd:2.4 + zayıf başlangıç durumu)
apache-ayar/lab.conf     sıkılaştırılmış yapılandırma
rapor/lab.conf.zayif     düzeltme öncesi yapılandırma
rapor/once.htm           Nikto raporu (önce)
rapor/sonra.htm          Nikto raporu (sonra)
rapor/dogrulama-*.txt    curl ile elle doğrulama çıktıları
rapor/RAPOR.md           çalışma raporu
```

## Çalıştırma

Gereksinimler: Docker, Git. Komutlar PowerShell içindir. Host'ta 8081 portu kullanılıyorsa `-p` değerini değiştirin.

**1. Nikto imajını oluşturun** (proje klasörünün dışında):

```powershell
git clone https://github.com/sullo/nikto.git ..\nikto
docker build -t nikto ..\nikto
```

Windows Defender `nikto.pl` dosyasını istenmeyen yazılım olarak işaretleyebilir. Güvenlik tarayıcıları için bu beklenen bir durumdur.

**2. Hedef sunucuyu zayıf yapılandırmayla başlatın:**

```powershell
Copy-Item apache-ayar\lab.conf lab.conf.guvenli
Copy-Item rapor\lab.conf.zayif apache-ayar\lab.conf

docker network create hardening-lab
docker build -t hardening-hedef .
docker run -d --name hardening-hedef --network hardening-lab -p 8081:80 `
  -v "${PWD}/apache-ayar:/usr/local/apache2/conf/lab" hardening-hedef
```

**3. Tarayın:**

```powershell
docker run --rm --network hardening-lab -v "${PWD}/rapor:/rapor" nikto `
  -h http://hardening-hedef -Tuning 123b -ask no -o /rapor/once.htm -Format htm
```

**4. Sıkılaştırılmış yapılandırmayı uygulayın:**

```powershell
Move-Item lab.conf.guvenli apache-ayar\lab.conf -Force
docker exec hardening-hedef rm -r htdocs/yedek
docker exec hardening-hedef httpd -t
docker exec hardening-hedef httpd -k graceful
```

**5. Tekrar tarayın** (3. adımdaki komut, çıktı dosyası `/rapor/sonra.htm`).

**Temizlik:**

```powershell
docker rm -f hardening-hedef
docker network rm hardening-lab
```

## Ortam

Windows 11, Docker Engine 29.10.2, Apache httpd 2.4.72, Nikto 2.6.1, curl 8.23.0
