import 'package:flutter/material.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';

/// Tab Akun sisi Staff: Profil, Sinkronisasi, Printer, Tema, Akhiri Shift, & Logout.
class TabAkunStaff extends StatelessWidget {
  const TabAkunStaff({
    super.key,
    required this.namaKasir,
    required this.emailKasir,
    required this.brand,
    required this.cabang,
    required this.sedangOnline,
    required this.jumlahPendingSync,
    required this.terakhirSync,
    required this.saatSinkronisasi,
    required this.saatBukaPrinter,
    required this.saatAkhiriShift,
    required this.saatLogout,
  });

  final String namaKasir;
  final String emailKasir;
  final Brand brand;
  final Cabang cabang;
  final bool sedangOnline;
  final int jumlahPendingSync;
  final String? terakhirSync;
  final VoidCallback saatSinkronisasi;
  final VoidCallback saatBukaPrinter;
  final VoidCallback saatAkhiriShift;
  final VoidCallback saatLogout;

  Future<void> _pilihTema(BuildContext context) async {
    final saatIni = TemaAplikasi.pengaturTema.value;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih Tema Aplikasi',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              for (final entri in [
                ('Ikuti Sistem', ThemeMode.system),
                ('Tema Terang', ThemeMode.light),
                ('Tema Gelap', ThemeMode.dark),
              ])
                ListTile(
                  leading: Icon(
                    entri.$2 == saatIni
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: entri.$2 == saatIni ? TemaAplikasi.biruUtama : null,
                  ),
                  title: Text(entri.$1),
                  onTap: () async {
                    TemaAplikasi.pengaturTema.value = entri.$2;
                    await DatabaseLokal.instansi.simpanNilaiSesi(
                      'tema_aplikasi',
                      TemaAplikasi.konversiKeTeks(entri.$2),
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inisial =
        namaKasir.trim().isNotEmpty ? namaKasir.trim()[0].toUpperCase() : 'K';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KartuKontainer(
                anak: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: TemaAplikasi.biruMuda,
                      child: Text(
                        inisial,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: TemaAplikasi.biruUtama,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            namaKasir,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (emailKasir.isNotEmpty)
                            Text(
                              emailKasir,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          const SizedBox(height: 3),
                          Text(
                            '${brand.nama} • ${cabang.nama}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: TemaAplikasi.biruUtama,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              KartuKontainer(
                padding: const EdgeInsets.symmetric(vertical: 6),
                anak: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        sedangOnline
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        color: sedangOnline
                            ? TemaAplikasi.hijauSukses
                            : TemaAplikasi.oranyePeringatan,
                      ),
                      title: const Text(
                        'Status Sinkronisasi Data',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${sedangOnline ? "Online" : "Offline"} • Antrean: $jumlahPendingSync\nTerakhir: ${UtilKeamanan.formatWaktu(terakhirSync)}',
                      ),
                      isThreeLine: true,
                      trailing: TextButton(
                        onPressed: saatSinkronisasi,
                        child: const Text('Sinkronkan'),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.print_outlined),
                      title: const Text('Printer Bluetooth'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: saatBukaPrinter,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.contrast_outlined),
                      title: const Text('Tema Aplikasi'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _pilihTema(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline_rounded),
                      title: const Text('Versi Aplikasi'),
                      trailing: const Text('v${ConfigAplikasi.versiAplikasi}'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Akhiri Shift (100% offline, kembali ke layar blur)
              ElevatedButton.icon(
                onPressed: saatAkhiriShift,
                icon: const Icon(Icons.lock_outline_rounded),
                label: const Text('Akhiri Shift (Kunci Layar)'),
              ),
              const SizedBox(height: 10),

              // Logout penuh dari cabang
              OutlinedButton.icon(
                onPressed: saatLogout,
                style: OutlinedButton.styleFrom(
                  foregroundColor: TemaAplikasi.merahBahaya,
                  side: const BorderSide(color: TemaAplikasi.merahBahaya),
                ),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Logout dari Cabang'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
