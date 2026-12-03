<p align="center">
  <img src="assets/images/netpulse_logo.jpg" alt="NetPulse Logo" width="160" style="border-radius: 36px; border: 1px solid #E4E4E7;" />
</p>

<h1 align="center">⚡ NetPulse</h1>

<p align="center">
  <strong>Mobile Network Telemetry, Real-Time Bandwidth & Daily Data Traffic Monitor</strong><br>
  <em>Proyek Mata Kuliah Mobile Computing (Semester 5) — UTS & Pengembangan Berkelanjutan menuju UAS</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Version-v1.1.0-18181B" alt="Version v1.1.0" />
  <img src="https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter&logoColor=white" alt="Flutter Version" />
  <img src="https://img.shields.io/badge/Dart-3.13.7-0175C2?logo=dart&logoColor=white" alt="Dart Version" />
  <img src="https://img.shields.io/badge/Platform-Android%20%7C%20Linux%20%7C%20Windows-3DDC84?logo=android&logoColor=white" alt="Platform Support" />
  <img src="https://img.shields.io/badge/Theme-System%20Light%20%2F%20Dark-18181B" alt="Theme System Adaptive" />
  <img src="https://img.shields.io/badge/Database-SQLite%20%2B%20OS%20Sync-0D9488" alt="SQLite OS Sync" />
  <img src="https://img.shields.io/badge/Tests-100%25%20Passing-success" alt="Tests Status" />
</p>

---

## 📖 Tentang Aplikasi

**NetPulse** adalah aplikasi *mobile network diagnostics*, pemantau *bandwidth throughput*, dan pelacak lalu lintas keluar-masuk paket data harian (*Incoming/RX* & *Outgoing/TX*) yang dirancang dengan prinsip fundamental **Mobile Computing**: efisiensi sumber daya perangkat bergerak, sinkronisasi data sistem operasi tingkat rendah (*kernel & Android `NetworkStatsManager`*), serta penyimpanan relasional **SQLite**.

Antarmuka aplikasi mengadopsi estetika minimalis **White Album (Light)** & **Obsidian (Dark)** yang **otomatis mengikuti System Night Mode perangkat**—baik di seluruh halaman aplikasi maupun pada *Home Screen Widget* Android.

---

## 📱 Fitur Utama Aplikasi

### 1. ⚡ Real-Time Speed Test & Bandwidth Engine
* **Speedometer Gauge Minimalis**: Visualisasi busur meteran $240^\circ$ berbasis `CustomPainter` dengan jarum penunjuk berpresisi tinggi.
* **Live Bandwidth Line Chart**: Kurva *Cubic Bezier* interaktif yang menampilkan fluktuasi *throughput* sesaat per jendela waktu 150 ms.
* **Pengukur Latensi (Ping) & Jitter**: Mengukur *Round-Trip Time (RTT)* dan variansi kestabilan paket data berdasarkan standar IETF.
* **Data Usage Counter**: Melacak total konsumsi kuota data (MB) selama pengujian berlangsung.

### 2. 📈 Daily Data Usage Monitor (SQLite + OS Auto-Sync) *(Baru di v1.1.0)*
* **Live Packet Stream (`RX` / `TX`)**: Pemantauan kecepatan paket data masuk (`↓`) dan keluar (`↑`) secara *real-time* (`B/s`, `KB/s`, `MB/s`).
* **Auto-Sync Database OS ↔ SQLite (`netpulse_usage.db`)**: Menyinkronkan catatan kuota harian bawaan OS Android (`NetworkStatsManager`) per tanggal (`YYYY-MM-DD`) ke database SQLite lokal menggunakan operasi `UPSERT` (`INSERT OR REPLACE`), dengan *fallback* otomatis `/proc/net/dev` (Linux) & `netstat -e` (Windows).
* **Filter Rentang Waktu & Jaringan**: Memantau total paket masuk & keluar (`MB` / `GB`) untuk **Hari Ini**, **7 Hari**, dan **30 Hari** pada kategori **Semua**, **Wi-Fi**, atau **Data Seluler**.
* **Per-App Traffic Breakdown**: Menampilkan rincian aplikasi paling boros kuota lengkap dengan ikon aplikasi, total pemakaian, serta rasio `↓ Masuk` & `↑ Keluar` (dengan izin resmi *Usage Access* Android).
* **Scalable Android Home Screen Widget (`1x1` hingga `3x3`)**: Widget layar depan yang dapat diubah ukurannya secara fleksibel (adaptif dari kotak ringkas `1x1` hingga kartu lengkap `3x3`), mendukung tombol `↻` *sync* instan dan *System Night Mode*.
* **Live Status Bar Notification (1 Baris)**: Opsi *toggle* bagi pengguna untuk menampilkan indikator kecepatan *live* (`↓ • ↑`) dan ringkasan kuota harian 1 baris langsung di bar notifikasi Android.

### 3. 🌐 Diagnostik Jaringan & Antarmuka Kernel (Network Info)
* **Deteksi Status Koneksi**: Mengidentifikasi transisi jaringan **Wi-Fi**, **Data Seluler (LTE/5G)**, atau **Offline**.
* **Identifikasi Publik**: Mengambil alamat **Public IP**, **Nama Operator / ISP**, serta **Geo-Location**.
* **Inspeksi Antarmuka Linux Kernel**: Membaca antarmuka jaringan fisik perangkat (`wlan0` untuk Wi-Fi, `rmnet_data` untuk modem seluler).
* **One-Tap Copy**: Menyalin alamat IP publik maupun lokal ke *clipboard* dengan satu sentuhan.

### 4. 📡 Alat Diagnostik Ping & Packet Loss
* **Pengujian Host Fleksibel**: Pengujian latensi ke server kustom maupun *preset chips* (*Cloudflare 1.1.1.1, Google 8.8.8.8, GitHub*).
* **Ringkasan Statistik**: Menghitung **Min Latency**, **Avg Latency**, **Max Latency**, dan persentase **Packet Loss (%)**.
* **Transmission Log**: Log riwayat transmisi paket dengan lencana status konektivitas.

### 5. 📊 Riwayat Pengujian Persisten (CRUD)
* **Penyimpanan Lokal Mandiri**: Seluruh riwayat pengujian tersimpan secara persisten dalam format dokumen JSON di *app internal storage*.
* **Ringkasan Analitik**: Menampilkan performa terbaik (*Best Speed*), kecepatan rata-rata (*Avg Speed*), serta latensi terendah.
* **Manajemen Data Lengkap (CRUD)**: Create otomatis setelah tes, Read terurut terbaru, Delete (*Swipe-to-Dismiss*), dan Clear All.

---

## 🔬 Arsitektur Teknis & Low-Level Mobile Computing

NetPulse menerapkan arsitektur **Layered Separation of Concerns** dengan jembatan **Native Platform Channel (`MethodChannel`)**:

```text
┌─────────────────────────────────────────────────────────────────┐
│                      PRESENTATION LAYER                         │
│  • SpeedTestScreen     • DataUsageScreen    • NetworkInfoScreen │
│  • PingToolScreen      • HistoryScreen                          │
│  • SpeedometerGauge    • LiveBandwidthChart • StatBadge         │
│  • Adaptive System Theme (White Album Light / Obsidian Dark)    │
└───────────────────────────────▲─────────────────────────────────┘
                                │
┌───────────────────────────────▼─────────────────────────────────┐
│                    SERVICE & NATIVE BRIDGE                      │
│  • DataUsageService     : OS ↔ SQLite Sync & Live Speed Stream  │
│  • UsageDatabaseService : SQLite (daily_device_usage, app_usage)│
│  • SpeedTestService     : Non-blocking HTTP Stream Chunking     │
│  • NetworkService       : ICMP/TCP Ping & Kernel Interfaces     │
│  • StorageService       : Persistent JSON History & Preferences │
└───────────────────────────────▲─────────────────────────────────┘
                                │ MethodChannel (Android Kotlin)
┌───────────────────────────────▼─────────────────────────────────┐
│                     NATIVE ANDROID LAYER                        │
│  • TrafficStatsHelper           : NetworkStatsManager & Traffic │
│  • DataUsageWidgetProvider      : Scalable 1x1–3x3 AppWidget    │
│  • DataUsageNotificationService : 1-Line Live Foreground Notif  │
└─────────────────────────────────────────────────────────────────┘
```

### 📐 Formulasi Matematika yang Digunakan:

1. **Throughput Bandwidth (Mbps):**
   $$\text{Throughput (Mbps)} = \frac{\Delta \text{Bytes} \times 8}{\Delta t \text{ (detik)} \times 1.000.000}$$
   *Dihitung secara bertahap setiap $\Delta t \ge 150 \text{ ms}$ menggunakan `http.ByteStream` untuk menjaga kelancaran 60 FPS pada UI.*

2. **Jitter (Variansi Kestabilan Latensi - RFC 3550):**
   $$\text{Jitter} = \frac{1}{N - 1} \sum_{i=1}^{N - 1} |RTT_{i+1} - RTT_i|$$

3. **Packet Loss Rate (%):**
   $$\text{Packet Loss} = \left( \frac{\text{Paket Dikirim} - \text{Paket Diterima}}{\text{Paket Dikirim}} \right) \times 100\%$$

---

## 📂 Struktur Direktori Proyek

```text
netpulse/
├── android/app/src/main/
│   ├── AndroidManifest.xml                  # Permission (Usage Stats, Notification, Foreground Service)
│   ├── kotlin/com/example/netpulse/
│   │   ├── MainActivity.kt                  # MethodChannel handler (com.example.netpulse/data_usage)
│   │   ├── TrafficStatsHelper.kt            # Query NetworkStatsManager harian & per aplikasi
│   │   ├── DataUsageWidgetProvider.kt       # Scalable AppWidgetProvider (1x1 s/d 3x3)
│   │   └── DataUsageNotificationService.kt  # Foreground Service notifikasi live 1 baris
│   └── res/
│       ├── layout/                          # widget_data_usage.xml & widget_data_usage_compact.xml
│       ├── drawable/                        # widget_background.xml, widget_stat_box.xml, widget_sync_pill.xml
│       ├── values/ & values-night/          # Palet warna Light & Dark otomatis untuk Home Screen Widget
│       └── xml/data_usage_widget_info.xml   # Konfigurasi ukuran & resize widget (1x1–3x3)
├── assets/
│   └── images/                              # Logo aplikasi (netpulse_logo.jpg & logo.svg)
├── lib/
│   ├── main.dart                            # Entry point & konfigurasi ThemeMode.system
│   ├── models/
│   │   ├── data_usage_model.dart            # Model trafik harian, per-app, live speed, & formatter MB/GB
│   │   └── test_result.dart                 # Model data riwayat speed test
│   ├── screens/
│   │   ├── data_usage_screen.dart           # Layar monitoring kuota, SQLite log, per-app, widget & notif
│   │   ├── history_screen.dart              # Layar riwayat & analitik CRUD speed test
│   │   ├── main_navigation_screen.dart      # Bottom navigation controller (5 tab)
│   │   ├── network_info_screen.dart         # Layar inspeksi antarmuka & IP
│   │   ├── ping_tool_screen.dart            # Layar alat uji ping & packet loss
│   │   └── speed_test_screen.dart           # Layar utama speedometer & chart
│   ├── services/
│   │   ├── data_usage_service.dart          # Orchestrator sync OS ↔ SQLite & live traffic stream
│   │   ├── usage_database_service.dart      # Service database lokal SQLite (sqflite / sqflite_common_ffi)
│   │   ├── network_service.dart             # Service inspeksi koneksi & ping
│   │   ├── speed_test_service.dart          # Engine download stream chunking
│   │   └── storage_service.dart             # Service persistensi file JSON lokal
│   ├── theme/
│   │   └── app_theme.dart                   # Tema adaptif White Album (Light) & Obsidian (Dark)
│   └── widgets/
│       ├── live_bandwidth_chart.dart        # CustomPainter grafik kurva Bezier
│       ├── speedometer_gauge.dart           # CustomPainter dial meteran 240°
│       └── stat_badge.dart                  # Komponen metrik ringkas
├── test/
│   ├── data_usage_model_test.dart           # Unit test formatter MB/GB & SQLite UPSERT auto-sync
│   └── widget_test.dart                     # Smoke test & automated widget verification
├── pubspec.yaml                             # Manajemen dependensi pustaka (v1.1.0+2)
└── README.md                                # Dokumentasi proyek
```

---

## 🚀 Panduan Menjalankan & Membangun Aplikasi

### Prasyarat:
* Flutter SDK $\ge$ 3.24.0
* Java OpenJDK 17 / 21
* Android SDK (API 34/35+)

### 1. Menjalankan di Mode Debug (Smartphone Android)
Hubungkan ponsel Android dengan mengaktifkan **USB Debugging**, lalu jalankan:
```bash
flutter run
```

### 2. Menjalankan di Linux Desktop (Tanpa HP)
```bash
flutter run -d linux
```

### 3. Membangun & Menginstal APK Rilis via ADB
```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```
*File APK siap pakai berlokasi di:* `build/app/outputs/flutter-apk/app-release.apk`

### 4. Membangun APK Ramping (Split ABI per Arsitektur)
Jika menginginkan ukuran berkas yang lebih kecil (~15–20 MB per prosesor):
```bash
flutter build apk --split-per-abi
```

---

## 🧪 Pengujian & Verifikasi Mutu Kode

Seluruh basis kode telah diverifikasi bebas dari peringatan sintaks dan lulus uji otomatis (termasuk pengujian operasi database SQLite):

```bash
flutter analyze   # Hasil: No issues found!
flutter test      # Hasil: All tests passed! (6/6)
```

---

## 👤 Pengembang Proyek

* **Nama Mahasiswa**: Alireza
* **Repositori GitHub**: [github.com/alirezanose/netpulse](https://github.com/alirezanose/netpulse)
* **Mata Kuliah**: Mobile Computing (Semester 5)
* **Karya**: Proyek UTS & Pengembangan Berkelanjutan menuju UAS
