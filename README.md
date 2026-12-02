
cat > README.md <<'EOF'
# HPC Job Queue System

Sistem Job Queue untuk penjadwalan dan distribusi pekerjaan pada cluster sederhana menggunakan Docker.

Project ini terdiri dari satu head node sebagai pengelola antrean dan dua compute node sebagai eksekutor job. Pengguna dapat mengirim job, melihat status job, dan memantau log scheduler melalui command `hpc`.

## Fitur

- Job submission melalui command line.
- Job queue menggunakan algoritma FIFO (First In, First Out).
- Distribusi job ke compute node menggunakan Round Robin.
- Eksekusi job melalui SSH.
- Pemrosesan job pada dua compute node.
- Pencatatan status, durasi, dan hasil eksekusi job.
- Monitoring status job dan log scheduler.
- Penyimpanan data job menggunakan Docker named volume.

## Arsitektur

Cluster terdiri dari tiga container:

| Node | Fungsi |
|---|---|
| `head` | Menerima job, mengelola antrean, menjalankan scheduler, dan memantau status job |
| `node01` | Compute node untuk menjalankan job |
| `node02` | Compute node untuk menjalankan job |

Komunikasi antar-container menggunakan Docker network `hpcnet`.

Data antrean, status, dan log job disimpan pada shared volume `/shared` yang digunakan oleh seluruh node.

## Teknologi

- Docker
- Docker Compose
- Ubuntu 22.04
- Bash Shell Script
- OpenSSH
- FIFO Scheduling
- Round Robin Scheduling

## Struktur Project

```text
hpc_cluster/
|-- Dockerfile
|-- compose.yaml
|-- hpc
|-- .env.example
|-- .dockerignore
|-- .gitignore
|-- README.md
`-- scripts/
    |-- submit_job.sh
    |-- scheduler.sh
    |-- run_job.sh
    |-- status.sh
    `-- test_cluster.sh
```

## Persyaratan

Sebelum menjalankan cluster, pastikan tersedia:

- Docker Engine atau Docker Desktop
- Docker Compose
- Bash shell
- Koneksi internet untuk mengunduh image dari Docker Hub

Untuk deployment, server harus dapat menjalankan Docker dan Docker Compose.

## Konfigurasi

### 1. Konfigurasi Docker Hub

Image cluster tersedia melalui Docker Hub.

Pastikan nilai image pada `compose.yaml` sesuai dengan repository dan tag yang sudah dipublikasikan.

Contoh:

```yaml
services:
  head:
    image: naqiyyah/hpc-job-queue-head:1.0.0

  node01:
    image: naqiyyah/hpc-job-queue-node:1.0.0

  node02:
    image: naqiyyah/hpc-job-queue-node:1.0.0
```

Jika menggunakan tag yang berbeda, sesuaikan tag image pada konfigurasi Compose.

### 2. Membuat file environment

Salin file contoh:

```bash
cp .env.example .env
```

Isi file `.env`:

```env
CLUSTER_PASSWORD=GANTI_DENGAN_PASSWORD_KUAT
```

Password tersebut digunakan untuk akun `clusteruser` pada container.

Jangan mengunggah file `.env` ke repository publik.

### 3. Memberikan permission script

Jalankan dari direktori project:

```bash
chmod +x hpc
chmod +x scripts/*.sh
```

Command `chmod` dijalankan melalui Linux, WSL, atau Bash, bukan Windows CMD.

## Deployment

### 1. Membuat folder deployment

Pada server yang akan menjalankan cluster:

```bash
mkdir -p ~/hpc-deployment
cd ~/hpc-deployment
```

Salin file berikut ke folder deployment:

```text
hpc-deployment/
├── compose.yaml
├── .env
└── hpc
```

Pastikan file `.env` sudah berisi password yang sesuai dan `compose.yaml` menggunakan image Docker Hub yang benar.

### 2. Mengunduh image

Jika repository Docker Hub bersifat public:

```bash
docker compose pull
```

Jika repository bersifat private, login terlebih dahulu:

```bash
docker login
docker compose pull
```

### 3. Menyalakan cluster

```bash
./hpc up
```

Periksa status container:

```bash
docker compose ps
```

Pastikan container berikut berjalan:

```text
head
node01
node02
```

## Konfigurasi SSH Antar-Node

SSH digunakan oleh head node untuk mengirim dan menjalankan job pada compute node.

Jalankan setup SSH satu kali setelah cluster pertama kali dinyalakan:

```bash
./hpc setup-ssh
```

Proses ini akan:

1. Membuat SSH key pada head node jika belum tersedia.
2. Mengirim public key ke `node01`.
3. Mengirim public key ke `node02`.
4. Menguji koneksi SSH ke kedua compute node.

Pada konfigurasi awal, `ssh-copy-id` dapat meminta password akun `clusteruser`.

Setelah konfigurasi selesai, scheduler menggunakan SSH key untuk komunikasi antar-node.

## Menjalankan Scheduler

Setelah SSH berhasil dikonfigurasi, jalankan scheduler:

```bash
./hpc scheduler
```

Scheduler berjalan di head node dan memantau antrean job.

Untuk melihat log scheduler:

```bash
./hpc logs
```

Tekan `Ctrl+C` untuk keluar dari tampilan log. Perintah tersebut hanya menghentikan proses pemantauan log, bukan scheduler yang berjalan di background.

## Penggunaan

### 1. Submit Job

Kirim job ke antrean:

```bash
./hpc submit "echo Hello World"
```

Contoh output:

```text
Job berhasil dimasukkan ke antrean.
Job ID : JOB-XXXXXXXX
Status : Queued
```

Job akan masuk ke antrean dan menunggu scheduler memprosesnya.

### 2. Melihat Status Semua Job

```bash
./hpc status
```

Perintah ini menampilkan daftar job beserta statusnya.

### 3. Melihat Detail Job

```bash
./hpc status JOB-ID
```

Ganti `JOB-ID` dengan ID job yang ingin diperiksa.

Informasi yang ditampilkan bergantung pada data status yang dicatat oleh sistem, seperti status job, node yang menjalankan job, durasi, dan log eksekusi.

### 4. Melihat Log Scheduler

```bash
./hpc logs
```

Perintah ini menampilkan log scheduler secara berkelanjutan.

### 5. Menghentikan Cluster

```bash
./hpc down
```

Perintah ini menghentikan container cluster tanpa menghapus named volume.

Untuk menyalakan kembali cluster:

```bash
./hpc up
```

Setelah container kembali berjalan, pastikan scheduler aktif. Jika belum, jalankan:

```bash
./hpc scheduler
```

## Penyimpanan Data

Data job disimpan pada Docker named volume yang digunakan oleh cluster.

Volume utama:

| Volume | Fungsi |
|---|---|
| `sharevol` | Menyimpan antrean, status, dan log job |
| `headssh` | Menyimpan SSH key dan konfigurasi SSH head |
| `node01ssh` | Menyimpan konfigurasi SSH node01 |
| `node02ssh` | Menyimpan konfigurasi SSH node02 |

Volume memungkinkan data tetap tersedia ketika container dihentikan dan dijalankan kembali, selama volume tidak dihapus.

## Testing

Project menyediakan script:

```bash
bash scripts/test_cluster.sh
```

Script tersebut menguji cluster lokal. Jika seluruh container sudah berjalan, script memakai cluster yang aktif tanpa me-restart-nya. Jika cluster belum berjalan, script membangun dan menyalakan cluster tanpa menghapus named volume. Catatan hasil ditambahkan ke `test_notes.md`.

Job dan SSH key tersimpan di named volume. Script pengujian tidak menjalankan `docker compose down -v`.

Untuk menghentikan cluster deployment secara normal, gunakan:

```bash
./hpc down
```

## Troubleshooting

### Container tidak berjalan

Periksa status container:

```bash
docker compose ps
```

Periksa log container:

```bash
docker compose logs head
docker compose logs node01
docker compose logs node02
```

### SSH antar-node gagal

Jalankan kembali konfigurasi SSH:

```bash
./hpc setup-ssh
```

Pastikan semua container berjalan dan hostname `node01` serta `node02` dapat diakses dari head node.

### Job tidak diproses

Pastikan scheduler sudah berjalan:

```bash
./hpc scheduler
```

Periksa log scheduler:

```bash
./hpc logs
```

Pastikan job sudah berhasil masuk ke antrean:

```bash
./hpc status
```

### Image tidak dapat diunduh

Pastikan nama repository dan tag pada `compose.yaml` sesuai dengan image yang tersedia di Docker Hub.

Jika repository private, lakukan login:

```bash
docker login
```

Kemudian:

```bash
docker compose pull
```

## Catatan Keamanan

- Jangan menyimpan password asli pada Dockerfile.
- Gunakan file `.env` untuk konfigurasi password.
- Jangan mengunggah `.env` ke repository publik.
- Jangan membagikan private SSH key.
- Jangan menjalankan script reset testing pada deployment yang menyimpan data penting.

## Author

HPC Job Queue System

Project ini dibuat untuk implementasi sistem job queue dan penjadwalan pekerjaan pada cluster sederhana menggunakan Docker.
EOF
