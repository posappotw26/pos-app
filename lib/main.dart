import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend/data/database_lokal.dart';
import 'backend/layanan/layanan_auth.dart';
import 'config/config_aplikasi.dart';
import 'config/tema_aplikasi.dart';
import 'frontend/auth/halaman_masuk.dart';
import 'frontend/komponen/notifikasi_popup.dart';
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

/// Scroll lembut (bouncing) di semua platform + mendukung drag mouse/stylus.
class _PerilakuScrollAplikasi extends MaterialScrollBehavior {
  const _PerilakuScrollAplikasi();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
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
          scrollBehavior: const _PerilakuScrollAplikasi(),
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 0.9,
            maxScaleFactor: 1.08,
            // Ketuk area kosong untuk menutup keyboard (UX form lebih nyaman).
            child: WadahNotifikasiPopup(
              anak: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  final fokus = FocusManager.instance.primaryFocus;
                  if (fokus != null && fokus.hasFocus) fokus.unfocus();
                },
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
          home: halamanAwal,
        );
      },
    );
  }
}
