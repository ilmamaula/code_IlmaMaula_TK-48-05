# maf_history: Register Geser 8-bit Empat Tahap

Tugas Verilog to Synthesis FPGA and GDS, mata kuliah Aplikasi Sistem Digital, Telkom University

**Ilma Maula | NIM 101032400169 | TK-48-05**

`maf_history` adalah subsistem dari tugas besar Moving Average Filter 4-tap. Modul ini menyimpan empat sampel 8-bit terbaru, bergeser saat `do_add = 1`, dan mengeluarkan sampel tertua pada `oldest_sample`.

Laporan lengkap: [Tugas_Verilog_to_Synthesis_FPGA_and_GDS_Ilma_Maula_101032400169.pdf](Tugas_Verilog_to_Synthesis_FPGA_and_GDS_Ilma_Maula_101032400169.pdf)

## Hasil

| Tahapan | Berkas utama | Hasil |
|---|---|---|
| 1. Modul RTL | `src/maf_history.v` | Verilog-2001, lint Verilator 0 error dan 0 warning |
| 2. Verifikasi fungsional | `tb/tb_maf_history.v` | 10/10 kategori PASS, 3.529 cek, 0 error |
| 3. Sintesis dan timing FPGA | `fpga/reports/` | Quartus Prime Lite 24.1std, Cyclone V 5CGXFC7D6F27C6: 8 ALM, 3 ALUT, 34 register, Fmax 103,64 MHz (Slow 85C) |
| 4. RTL-to-GDSII | `librelane/gds/maf_history.gds` | LibreLane 3.1.1, SKY130A: DRC 0, LVS 0, setup +29,891 ns dan hold +0,105 ns pada periode 40 ns |

Lokasi pin FPGA belum ditetapkan dan desain belum diuji pada board fisik.

## Struktur

```
src/        RTL maf_history.v
tb/         testbench self-checking, vektor uji, log, dan VCD
fpga/       wrapper fpga_top.v, proyek Quartus, SDC, dan report
librelane/  konfigurasi, GDS, dan hasil akhir run
results/    ringkasan simulasi, metrik ASIC, dan gambar laporan
scripts/    skrip pendukung
```

`librelane/runs/` hanya memuat hasil akhir serta langkah STA, DRC, dan LVS, supaya ukuran repositori tetap kecil.

## Menjalankan ulang

```bash
make lint        # Verilator
make sim         # Icarus Verilog, testbench self-checking
make synth       # Yosys, sintesis generik
make fpga-sim    # simulasi wrapper FPGA
make fpga        # simulasi wrapper + kompilasi Quartus
make asic        # alur LibreLane RTL-to-GDSII
make postroute   # simulasi netlist pasca-rute (butuh PDK SKY130)
make bukti-sim   # tampilkan bukti di terminal; juga bukti-fpga dan bukti-asic
```
