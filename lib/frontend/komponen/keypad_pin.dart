import 'package:flutter/material.dart';

import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';

/// Komponen input PIN responsif (mendukung 6 digit Owner maupun 4 digit Staff)
/// dengan indikator titik, keypad angka ergonomis, dan tombol Submit + Cooldown.
class KeypadPin extends StatelessWidget {
  const KeypadPin({
    super.key,
    required this.pinSaatIni,
    required this.saatTambahAngka,
    required this.saatHapusAngka,
    required this.saatSubmit,
    required this.teksTombolSubmit,
    this.panjangPin = ConfigAplikasi.panjangPinOwner,
    this.panjangDiterima,
    this.sedangMemuat = false,
    this.sisaCooldownDetik = 0,
    this.pesanError,
  });

  final String pinSaatIni;
  final ValueChanged<String> saatTambahAngka;
  final VoidCallback saatHapusAngka;
  final VoidCallback saatSubmit;
  final String teksTombolSubmit;
  final int panjangPin;

  /// Jika diisi, tombol submit aktif saat panjang PIN ada di daftar ini.
  /// Dipakai keypad shift: 4 digit karyawan atau 6 digit Super PIN Owner.
  final List<int>? panjangDiterima;
  final bool sedangMemuat;
  final int sisaCooldownDetik;
  final String? pesanError;

  bool get _bisaSubmit {
    if (sedangMemuat || sisaCooldownDetik > 0) return false;
    final diterima = panjangDiterima;
    if (diterima != null && diterima.isNotEmpty) {
      return diterima.contains(pinSaatIni.length);
    }
    return pinSaatIni.length == panjangPin;
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaUtama =
        temaGelap ? const Color(0xFF60A5FA) : TemaAplikasi.biruUtama;
    final warnaGaris =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Kotak Indikator PIN (Responsif agar 6 digit tidak pernah overflow di layar kecil)
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 336),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(panjangPin, (indeks) {
              final terisi = indeks < pinSaatIni.length;
              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  height: 48,
                  margin: EdgeInsets.symmetric(
                    horizontal: panjangPin >= 6 ? 3.5 : 6,
                  ),
                  decoration: BoxDecoration(
                    color: terisi
                        ? (temaGelap
                            ? const Color(0xFF1E3A5F)
                            : TemaAplikasi.biruMuda)
                        : (temaGelap
                            ? TemaAplikasi.permukaanGelap
                            : TemaAplikasi.permukaanTerang),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: terisi ? warnaUtama : warnaGaris,
                      width: terisi ? 2 : 1.3,
                    ),
                  ),
                  child: Center(
                    child: AnimatedScale(
                      scale: terisi ? 1 : 0,
                      duration: const Duration(milliseconds: 140),
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: warnaUtama,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),

        const SizedBox(height: 14),

        // Pesan Error atau Informasi Cooldown
        if (pesanError != null && pesanError!.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: TemaAplikasi.merahBahaya.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: TemaAplikasi.merahBahaya.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              pesanError!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: temaGelap
                    ? const Color(0xFFFCA5A5)
                    : TemaAplikasi.merahBahaya,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else
          const SizedBox(height: 4),

        // Tombol Submit / Hitung Mundur Cooldown
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _bisaSubmit ? saatSubmit : null,
            child: sedangMemuat
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    sisaCooldownDetik > 0
                        ? 'Tunggu $sisaCooldownDetik detik'
                        : teksTombolSubmit,
                  ),
          ),
        ),

        const SizedBox(height: 16),

        // Grid Keypad Angka 0-9 + Hapus
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            children: [
              _barisAngka(context, ['1', '2', '3']),
              const SizedBox(height: 9),
              _barisAngka(context, ['4', '5', '6']),
              const SizedBox(height: 9),
              _barisAngka(context, ['7', '8', '9']),
              const SizedBox(height: 9),
              Row(
                children: [
                  const Expanded(child: SizedBox(height: 52)),
                  const SizedBox(width: 9),
                  Expanded(child: _tombolAngka(context, '0')),
                  const SizedBox(width: 9),
                  Expanded(child: _tombolHapus(context)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _barisAngka(BuildContext context, List<String> daftarAngka) {
    return Row(
      children: [
        Expanded(child: _tombolAngka(context, daftarAngka[0])),
        const SizedBox(width: 9),
        Expanded(child: _tombolAngka(context, daftarAngka[1])),
        const SizedBox(width: 9),
        Expanded(child: _tombolAngka(context, daftarAngka[2])),
      ],
    );
  }

  Widget _tombolAngka(BuildContext context, String angka) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final latar = temaGelap
        ? TemaAplikasi.permukaanGelap
        : TemaAplikasi.permukaanTerang;
    final garis =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

    return Material(
      color: latar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: garis, width: 1.2),
      ),
      child: InkWell(
        onTap: sedangMemuat ? null : () => saatTambahAngka(angka),
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 52,
          child: Center(
            child: Text(
              angka,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tombolHapus(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final latar = temaGelap
        ? TemaAplikasi.permukaanGelap
        : TemaAplikasi.biruMuda.withValues(alpha: 0.6);
    final garis =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

    return Material(
      color: latar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: garis, width: 1.2),
      ),
      child: InkWell(
        onTap: sedangMemuat ? null : saatHapusAngka,
        borderRadius: BorderRadius.circular(14),
        child: const SizedBox(
          height: 52,
          child: Center(
            child: Icon(Icons.backspace_outlined, size: 22),
          ),
        ),
      ),
    );
  }
}
