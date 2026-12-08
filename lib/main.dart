import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend/data/database_lokal.dart';
import 'backend/layanan/layanan_auth.dart';
import 'config/config_aplikasi.dart';
import 'config/tema_aplikasi.dart';
import 'frontend/auth/halaman_masuk.dart';
import 'frontend/owner/dashboard_owner.dart';
import 'frontend/staff/dashboard_staff.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi Supabase hanya menggunakan URL & Publishable Key publik.
  await Supabase.initialize(
    url: ConfigAplikasi.supabaseUrl,
    publishableKey: ConfigAplikasi.supabasePublishableKey,
  );

  // Muat preferensi tema tersimpan dari SQLite lokal.
  final temaTersimpan =
      await DatabaseLokal.instansi.ambilNilaiSesi('tema_aplikasi');
  TemaAplikasi.pengaturTema.value = TemaAplikasi.konversiDariTeks(temaTersimpan);

  // Cek sesi aktif lokal (Owner maupun Staff) secara offline-first.
  final statusAwal = await LayananAuth.instansi.cekStatusAwal();

  runApp(AplikasiPos(statusAwal: statusAwal));
}

class AplikasiPos extends StatelessWidget {
  const AplikasiPos({
    super.key,
    required this.statusAwal,
  });

  final StatusAwalAplikasi statusAwal;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: TemaAplikasi.pengaturTema,
      builder: (context, modeTema, _) {
        Widget halamanAwal = const HalamanMasuk();

        if (statusAwal.sesiAktif) {
          if (statusAwal.peranAktif == 'staff' &&
              statusAwal.brandStaff != null &&
              statusAwal.cabangStaff != null) {
            halamanAwal = DashboardStaff(
              brandAwal: statusAwal.brandStaff!,
              cabangAwal: statusAwal.cabangStaff!,
            );
          } else if (statusAwal.profilOwner != null) {
            halamanAwal = DashboardOwner(profilAwal: statusAwal.profilOwner!);
          }
        }

        return MaterialApp(
          title: ConfigAplikasi.namaAplikasi,
          debugShowCheckedModeBanner: false,
          theme: TemaAplikasi.temaTerang(),
          darkTheme: TemaAplikasi.temaGelap(),
          themeMode: modeTema,
          home: halamanAwal,
        );
      },
    );
  }
}
