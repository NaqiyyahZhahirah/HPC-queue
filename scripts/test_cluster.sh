#!/usr/bin/env bash
# Uji lokal cluster HPC + job scheduler (1 head + 2 node).
# Jalankan dari folder yang berisi compose.yaml:   bash test_cluster.sh
# Hasil: tampil di terminal + tersimpan di test_notes.md (nama tes, deskripsi, status)
# CATATAN: skrip ini mereset cluster di awal (docker compose down -v) supaya hasil bersih.

NOTES="test_notes.md"
PASS=0; FAIL=0; N=0
HEXEC=(docker exec -u clusteruser -e HOME=/home/clusteruser head)
SCRIPTS=/opt/hpc/scripts
JQ=/shared/jobqueue

{
  echo "# Catatan Hasil Uji Cluster HPC"
  echo "Tanggal uji: $(date '+%d/%m/%Y %H:%M')"
  echo
  echo "| No | Nama Tes | Deskripsi | Status |"
  echo "|----|----------|-----------|--------|"
} > "$NOTES"

# t "nama" "deskripsi" perintah...
t() {
  local name="$1" desc="$2"; shift 2
  N=$((N+1))
  if "$@" >/dev/null 2>&1; then s="LULUS"; PASS=$((PASS+1)); else s="GAGAL"; FAIL=$((FAIL+1)); fi
  printf "%2d. [%s] %s\n" "$N" "$s" "$name"
  echo "| $N | $name | $desc | $s |" >> "$NOTES"
}

# Submit job lewat head, cetak Job ID
submit() { "${HEXEC[@]}" bash $SCRIPTS/submit_job.sh "$1" | awk '/Job ID/{print $4}'; }
# Tunggu job selesai (masuk folder done), maks 60 detik
wait_done() {
  for _ in $(seq 1 60); do
    docker exec head test -d "$JQ/done/$1" && return 0
    sleep 1
  done
  return 1
}
jobfile() { docker exec head cat "$JQ/done/$1/$2" 2>/dev/null; }

echo ">> Reset, build & start cluster..."
docker compose down -v >/dev/null 2>&1
docker compose up -d --build || { echo "Gagal menjalankan compose"; exit 1; }
sleep 5
echo

NODES="head node01 node02"

t "Validasi compose" "compose.yaml valid dan tidak ada error sintaks" docker compose config -q

for n in $NODES; do
  t "Container $n berjalan" "Container $n berstatus running" \
    bash -c "[ \"\$(docker inspect -f '{{.State.Running}}' $n)\" = true ]"
done
for n in $NODES; do
  t "Hostname $n benar" "Hostname di dalam container $n sesuai namanya" \
    bash -c "[ \"\$(docker exec $n hostname)\" = $n ]"
done
for n in $NODES; do
  t "Software terpasang di $n" "Editor (nano, vim), openssh-server (sshd), openssh-client (ssh) tersedia di $n" \
    bash -c "docker exec $n bash -c 'command -v nano && command -v vim && command -v ssh && test -x /usr/sbin/sshd'"
done
for n in $NODES; do
  t "sshd aktif di $n" "Service SSH server berjalan di $n" docker exec "$n" pgrep -x sshd
done
for n in node01 node02; do
  t "Ping head -> $n" "Head dapat menjangkau $n lewat nama host di jaringan hpcnet" docker exec head ping -c 2 -W 2 "$n"
done

docker exec head bash -c 'echo "uji-shared-$(date +%s)" > /shared/tes.txt'
for n in node01 node02; do
  t "Shared volume terbaca di $n" "File yang ditulis head di /shared terbaca dari $n" \
    bash -c "[ \"\$(docker exec $n cat /shared/tes.txt)\" = \"\$(docker exec head cat /shared/tes.txt)\" ]"
done

# --- Siapkan kunci SSH untuk scheduler (~/.ssh/hpc_queue di head) ---
"${HEXEC[@]}" bash -c '[ -f ~/.ssh/hpc_queue ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/hpc_queue -q; cp ~/.ssh/hpc_queue.pub /shared/hpc_queue.pub'
for n in node01 node02; do
  docker exec -u clusteruser "$n" bash -c 'cat /shared/hpc_queue.pub >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys'
done

for n in node01 node02; do
  t "SSH head -> $n (kunci)" "Login SSH dari head ke $n tanpa password memakai kunci hpc_queue, menjalankan hostname" \
    bash -c "[ \"\$(docker exec -u clusteruser -e HOME=/home/clusteruser head ssh -i /home/clusteruser/.ssh/hpc_queue -o StrictHostKeyChecking=accept-new -o BatchMode=yes clusteruser@$n hostname)\" = $n ]"
done

# --- Scheduler ---
docker exec -d -u clusteruser -e HOME=/home/clusteruser head bash -c "bash $SCRIPTS/scheduler.sh > /tmp/scheduler.log 2>&1"
sleep 3
t "Scheduler berjalan" "scheduler.sh aktif di head dan mencetak 'Scheduler aktif'" \
  docker exec head grep -q "Scheduler aktif" /tmp/scheduler.log
t "Scheduler tunggal (lock)" "Scheduler kedua ditolak karena lock (tidak boleh ada dua scheduler)" \
  bash -c "docker exec -u clusteruser -e HOME=/home/clusteruser head bash $SCRIPTS/scheduler.sh 2>&1 | grep -q 'Scheduler lain sedang berjalan'"

# Job sederhana
J1=$(submit "hostname")
t "Submit job" "submit_job.sh menghasilkan Job ID dan job masuk antrean/diproses" bash -c "[[ '$J1' == JOB-* ]]"
wait_done "$J1"
t "Job selesai (Completed)" "Job 'hostname' selesai dengan status Completed dan exit code 0" \
  bash -c "[ \"$(jobfile "$J1" status)\" = Completed ] && [ \"$(jobfile "$J1" exit_code)\" = 0 ]"
t "Output job di log" "Log job berisi nama node tempat job dijalankan" \
  bash -c "docker exec head grep -Eq 'Node: (node01|node02)' $JQ/logs/$J1.log"

# Job gagal
J2=$(submit "exit 3")
wait_done "$J2"
t "Job gagal terdeteksi" "Job 'exit 3' berstatus Failed dengan exit code 3" \
  bash -c "[ \"$(jobfile "$J2" status)\" = Failed ] && [ \"$(jobfile "$J2" exit_code)\" = 3 ]"

# Paralel + round robin: 2 job sleep 5 dikirim bersamaan
START=$(date +%s)
J3=$(submit "sleep 5"); J4=$(submit "sleep 5")
wait_done "$J3"; wait_done "$J4"
ELAPSED=$(( $(date +%s) - START ))
t "Dua node dipakai berbeda" "Dua job bersamaan dijalankan di node berbeda (node01 dan node02)" \
  bash -c "[ \"$(jobfile "$J3" node)\" != \"$(jobfile "$J4" node)\" ]"
t "Eksekusi paralel" "Dua job sleep 5 selesai < 9 detik total (berjalan paralel, bukan berurutan)" \
  bash -c "[ $ELAPSED -lt 9 ]"

# Antrean: 4 job, 2 node -> semua selesai
IDS=(); for i in 1 2 3 4; do IDS+=("$(submit "sleep 2; hostname")"); done
OK=1; for id in "${IDS[@]}"; do wait_done "$id" || OK=0; done
t "Antrean 4 job / 2 node" "Empat job diantrekan dan semuanya selesai (job menunggu saat kedua node sibuk)" bash -c "[ $OK = 1 ]"

t "status.sh daftar job" "status.sh menampilkan daftar job beserta Job ID" \
  bash -c "docker exec head bash $SCRIPTS/status.sh | grep -q '$J1'"
t "status.sh detail job" "status.sh <ID> menampilkan detail dan log job" \
  bash -c "docker exec head bash $SCRIPTS/status.sh '$J1' | grep -q 'Status       : Completed'"
t "File sementara dibersihkan" "run_job.sh menghapus file command/runner sementara di /tmp node" \
  bash -c "! docker exec node01 bash -c 'ls /tmp/JOB-* 2>/dev/null | grep -q .' && ! docker exec node02 bash -c 'ls /tmp/JOB-* 2>/dev/null | grep -q .'"

echo
echo "Ringkasan: $PASS lulus, $FAIL gagal (detail di $NOTES)"
echo >> "$NOTES"
echo "**Ringkasan:** $PASS lulus, $FAIL gagal." >> "$NOTES"
echo "Log scheduler : docker exec head cat /tmp/scheduler.log"
echo "Bersih-bersih : docker compose down -v"