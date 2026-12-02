# Catatan Hasil Uji Cluster HPC
Tanggal uji: 02/12/2026 13:46

| No | Nama Tes | Deskripsi | Status |
|----|----------|-----------|--------|

## Uji 02/12/2026 15:43:06

| No | Nama Tes | Deskripsi | Status |
|----|----------|-----------|--------|
| 1 | Validasi compose | compose.yaml valid dan konfigurasi environment tersedia | LULUS |
| 2 | Container head berjalan | Container head berstatus running | LULUS |
| 3 | Container node01 berjalan | Container node01 berstatus running | LULUS |
| 4 | Container node02 berjalan | Container node02 berstatus running | LULUS |
| 5 | Hostname head benar | Hostname di dalam container head sesuai namanya | LULUS |
| 6 | Hostname node01 benar | Hostname di dalam container node01 sesuai namanya | LULUS |
| 7 | Hostname node02 benar | Hostname di dalam container node02 sesuai namanya | LULUS |
| 8 | Software terpasang di head | nano, vim, ssh, dan sshd tersedia di head | LULUS |
| 9 | Software terpasang di node01 | nano, vim, ssh, dan sshd tersedia di node01 | LULUS |
| 10 | Software terpasang di node02 | nano, vim, ssh, dan sshd tersedia di node02 | LULUS |
| 11 | sshd aktif di head | Service SSH server berjalan di head | LULUS |
| 12 | sshd aktif di node01 | Service SSH server berjalan di node01 | LULUS |
| 13 | sshd aktif di node02 | Service SSH server berjalan di node02 | LULUS |
| 14 | Ping head -> node01 | Head dapat menjangkau node01 melalui jaringan hpcnet | LULUS |
| 15 | Ping head -> node02 | Head dapat menjangkau node02 melalui jaringan hpcnet | LULUS |
| 16 | Shared volume terbaca di node01 | File uji dari head terbaca di node01 | LULUS |
| 17 | Shared volume terbaca di node02 | File uji dari head terbaca di node02 | LULUS |
| 18 | SSH head -> node01 tanpa password | Login SSH berbasis kunci berhasil dan hostname sesuai | LULUS |
| 19 | SSH head -> node02 tanpa password | Login SSH berbasis kunci berhasil dan hostname sesuai | LULUS |
| 20 | Scheduler berjalan | scheduler.sh aktif di head | LULUS |
| 21 | Scheduler tunggal (lock) | Scheduler kedua ditolak oleh file lock | LULUS |
| 22 | Submit job | submit_job.sh menghasilkan Job ID | LULUS |
| 23 | Job sederhana selesai | Job hostname Completed dengan exit code 0 | LULUS |
| 24 | Output job di log | Log job mencatat compute node yang menjalankannya | LULUS |
| 25 | Job gagal terdeteksi | Job exit 3 berstatus Failed dengan exit code 3 | LULUS |
| 26 | Dua node dipakai | Dua job sleep selesai pada node berbeda | LULUS |
| 27 | Antrean 4 job selesai | Empat job yang disubmit semuanya masuk folder done | LULUS |
| 28 | status.sh daftar job | Daftar status menampilkan Job ID | GAGAL |
| 29 | status.sh detail job | Detail job menampilkan status Completed | GAGAL |
| 30 | File sementara dibersihkan | File command dan runner sementara di node dihapus | LULUS |

**Ringkasan uji 20261202154305-4017:** 28 lulus, 2 gagal.

## Uji 02/12/2026 15:45:58

| No | Nama Tes | Deskripsi | Status |
|----|----------|-----------|--------|
| 1 | Validasi compose | compose.yaml valid dan konfigurasi environment tersedia | LULUS |
| 2 | Container head berjalan | Container head berstatus running | LULUS |
| 3 | Container node01 berjalan | Container node01 berstatus running | LULUS |
| 4 | Container node02 berjalan | Container node02 berstatus running | LULUS |
| 5 | Hostname head benar | Hostname di dalam container head sesuai namanya | LULUS |
| 6 | Hostname node01 benar | Hostname di dalam container node01 sesuai namanya | LULUS |
| 7 | Hostname node02 benar | Hostname di dalam container node02 sesuai namanya | LULUS |
| 8 | Software terpasang di head | nano, vim, ssh, dan sshd tersedia di head | LULUS |
| 9 | Software terpasang di node01 | nano, vim, ssh, dan sshd tersedia di node01 | LULUS |
| 10 | Software terpasang di node02 | nano, vim, ssh, dan sshd tersedia di node02 | LULUS |
| 11 | sshd aktif di head | Service SSH server berjalan di head | LULUS |
| 12 | sshd aktif di node01 | Service SSH server berjalan di node01 | LULUS |
| 13 | sshd aktif di node02 | Service SSH server berjalan di node02 | LULUS |
| 14 | Ping head -> node01 | Head dapat menjangkau node01 melalui jaringan hpcnet | LULUS |
| 15 | Ping head -> node02 | Head dapat menjangkau node02 melalui jaringan hpcnet | LULUS |
| 16 | Shared volume terbaca di node01 | File uji dari head terbaca di node01 | LULUS |
| 17 | Shared volume terbaca di node02 | File uji dari head terbaca di node02 | LULUS |
| 18 | SSH head -> node01 tanpa password | Login SSH berbasis kunci berhasil dan hostname sesuai | LULUS |
| 19 | SSH head -> node02 tanpa password | Login SSH berbasis kunci berhasil dan hostname sesuai | LULUS |
| 20 | Scheduler berjalan | scheduler.sh aktif di head | LULUS |
| 21 | Scheduler tunggal (lock) | Scheduler kedua ditolak oleh file lock | LULUS |
| 22 | Submit job | submit_job.sh menghasilkan Job ID | LULUS |
| 23 | Job sederhana selesai | Job hostname Completed dengan exit code 0 | LULUS |
| 24 | Output job di log | Log job mencatat compute node yang menjalankannya | LULUS |
| 25 | Job gagal terdeteksi | Job exit 3 berstatus Failed dengan exit code 3 | LULUS |
| 26 | Dua node dipakai | Dua job sleep selesai pada node berbeda | LULUS |
| 27 | Antrean 4 job selesai | Empat job yang disubmit semuanya masuk folder done | LULUS |
| 28 | status.sh daftar job | Daftar status menampilkan Job ID | LULUS |
| 29 | status.sh detail job | Detail job menampilkan status Completed | LULUS |
| 30 | File sementara dibersihkan | File command dan runner sementara di node dihapus | LULUS |

**Ringkasan uji 20261202154556-5248:** 30 lulus, 0 gagal.
