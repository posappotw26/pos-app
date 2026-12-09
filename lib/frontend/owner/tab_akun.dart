import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_auth.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';

/// Tab Akun sisi Owner: Profil, Ubah PIN, Sinkronisasi, Tema, Bantuan, & Logout.
class TabAkun extends StatefulWidget {
  const TabAkun({
    super.key,
    required this.profil,
    required this.sedangOnline,
    required this.jumlahPendingSync,
    required this.terakhirSync,
    required this.saatProfilBerubah,
    required this.saatSinkronisasi,
    required this.saatLogoutBerhasil,
  });

  final ProfilOwner profil;
  final bool sedangOnline;
  final int jumlahPendingSync;
  final String? terakhirSync;
  final ValueChanged<ProfilOwner> saatProfilBerubah;
  final Future<void> Function() saatSinkronisasi;
  final VoidCallback saatLogoutBerhasil;

  @override
  State<TabAkun> createState() => _TabAkunState();
}

class _TabAkunState extends State<TabAkun> {
  bool _sedangSync = false;
  bool _sedangLogout = false;

  String _formatWaktuSync(String? iso) {
    if (iso == null || iso.isEmpty) return 'Belum pernah';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Belum pernah';
    final tgl = dt.day.toString().padLeft(2, '0');
    final bln = dt.month.toString().padLeft(2, '0');
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '$tgl/$bln/${dt.year} $jam:$mnt';
  }

  Future<void> _dialogEditNama() async {
    final pengontrol = TextEditingController(text: widget.profil.nama);
    final hasilNama = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Nama Owner'),
        content: TextField(
          controller: pengontrol,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama Lengkap',
            hintText: 'Masukkan nama Anda',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, pengontrol.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (hasilNama == null || hasilNama.isEmpty || hasilNama == widget.profil.nama) {
      return;
    }

    final respon = await LayananAuth.instansi.perbaruiNamaOwner(hasilNama);
    if (!mounted) return;

    if (respon.profil != null) {
      widget.saatProfilBerubah(respon.profil!);
    }
    _tampilkanPesan(respon.pesan ?? 'Nama diperbarui.');
  }

  Future<void> _dialogUbahPin() async {
    final ctrlLama = TextEditingController();
    final ctrlBaru = TextEditingController();
    final ctrlKonfirmasi = TextEditingController();
    bool sembunyiLama = true;
    bool sembunyiBaru = true;
    bool sembunyiKonf = true;
    bool sedangSimpan = false;
    String? errorLokal;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final temaGelap = Theme.of(ctx).brightness == Brightness.dark;
          final warnaAksen =
              temaGelap ? const Color(0xFF60A5FA) : TemaAplikasi.biruUtama;
          final teksSekunder = temaGelap
              ? TemaAplikasi.teksSekunderGelap
              : TemaAplikasi.teksSekunderTerang;

          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                22,
                4,
                22,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: temaGelap
                              ? const Color(0xFF1E3A5F)
                              : TemaAplikasi.biruMuda,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.shield_outlined,
                          color: warnaAksen,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ubah PIN Owner',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Masukkan ${ConfigAplikasi.panjangPinOwner} digit angka yang berbeda dari PIN lama.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: teksSekunder,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // PIN Lama
                  TextField(
                    controller: ctrlLama,
                    keyboardType: TextInputType.number,
                    obscureText: sembunyiLama,
                    maxLength: ConfigAplikasi.panjangPinOwner,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) {
                      if (errorLokal != null) setModal(() => errorLokal = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'PIN Lama',
                      hintText: '6 digit PIN saat ini',
                      counterText: '',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setModal(() => sembunyiLama = !sembunyiLama),
                        icon: Icon(
                          sembunyiLama
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // PIN Baru
                  TextField(
                    controller: ctrlBaru,
                    keyboardType: TextInputType.number,
                    obscureText: sembunyiBaru,
                    maxLength: ConfigAplikasi.panjangPinOwner,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) {
                      if (errorLokal != null) setModal(() => errorLokal = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'PIN Baru',
                      hintText: '6 digit PIN baru',
                      counterText: '',
                      prefixIcon: const Icon(Icons.pin_outlined),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setModal(() => sembunyiBaru = !sembunyiBaru),
                        icon: Icon(
                          sembunyiBaru
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Konfirmasi PIN Baru
                  TextField(
                    controller: ctrlKonfirmasi,
                    keyboardType: TextInputType.number,
                    obscureText: sembunyiKonf,
                    maxLength: ConfigAplikasi.panjangPinOwner,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) {
                      if (errorLokal != null) setModal(() => errorLokal = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Konfirmasi PIN Baru',
                      hintText: 'Ulangi 6 digit PIN baru',
                      counterText: '',
                      prefixIcon: const Icon(Icons.verified_user_outlined),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setModal(() => sembunyiKonf = !sembunyiKonf),
                        icon: Icon(
                          sembunyiKonf
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),

                  if (errorLokal != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: TemaAplikasi.merahBahaya.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: TemaAplikasi.merahBahaya,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorLokal!,
                              style: const TextStyle(
                                color: TemaAplikasi.merahBahaya,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: sedangSimpan
                        ? null
                        : () async {
                            final lama = ctrlLama.text.trim();
                            final baru = ctrlBaru.text.trim();
                            final konf = ctrlKonfirmasi.text.trim();

                            if (lama.length != ConfigAplikasi.panjangPinOwner ||
                                baru.length != ConfigAplikasi.panjangPinOwner) {
                              setModal(
                                () => errorLokal =
                                    'PIN Owner harus tepat ${ConfigAplikasi.panjangPinOwner} digit angka.',
                              );
                              return;
                            }
                            if (baru == lama) {
                              setModal(
                                () => errorLokal =
                                    'PIN baru tidak boleh sama dengan PIN lama.',
                              );
                              return;
                            }
                            if (baru != konf) {
                              setModal(
                                () => errorLokal =
                                    'Konfirmasi PIN baru tidak cocok.',
                              );
                              return;
                            }

                            setModal(() {
                              sedangSimpan = true;
                              errorLokal = null;
                            });
                            final respon =
                                await LayananAuth.instansi.ubahPinOwner(
                              pinLama: lama,
                              pinBaru: baru,
                            );
                            if (!ctx.mounted) return;

                            if (respon.tipe == TipeHasilAuth.suksesDashboard) {
                              if (respon.profil != null) {
                                widget.saatProfilBerubah(respon.profil!);
                              }
                              Navigator.pop(ctx);
                              _tampilkanPesan(
                                respon.pesan ?? 'PIN berhasil diubah.',
                              );
                            } else {
                              setModal(() {
                                sedangSimpan = false;
                                errorLokal =
                                    respon.pesan ?? 'PIN lama salah.';
                              });
                            }
                          },
                    child: sedangSimpan
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.3,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Simpan PIN Baru'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: sedangSimpan ? null : () => Navigator.pop(ctx),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _jalankanSync() async {
    if (_sedangSync) return;
    setState(() => _sedangSync = true);
    await widget.saatSinkronisasi();
    if (mounted) {
      setState(() => _sedangSync = false);
    }
  }

  Future<void> _pilihTema() async {
    final modeSaatIni = TemaAplikasi.pengaturTema.value;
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
              const SizedBox(height: 12),
              _opsiTema(ctx, 'Ikuti Sistem', ThemeMode.system, modeSaatIni),
              _opsiTema(ctx, 'Tema Terang', ThemeMode.light, modeSaatIni),
              _opsiTema(ctx, 'Tema Gelap', ThemeMode.dark, modeSaatIni),
            ],
          ),
        ),
      ),
    );
  }

  Widget _opsiTema(
    BuildContext ctx,
    String label,
    ThemeMode nilai,
    ThemeMode saatIni,
  ) {
    final terpilih = nilai == saatIni;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(
        terpilih ? Icons.radio_button_checked : Icons.radio_button_off,
        color: terpilih ? TemaAplikasi.biruUtama : null,
      ),
      title: Text(label),
      onTap: () async {
        TemaAplikasi.pengaturTema.value = nilai;
        await DatabaseLokal.instansi.simpanNilaiSesi(
          'tema_aplikasi',
          TemaAplikasi.konversiKeTeks(nilai),
        );
        if (ctx.mounted) Navigator.pop(ctx);
      },
    );
  }

  Future<void> _prosesLogout() async {
    if (_sedangLogout) return;

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari akun Owner?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: TemaAplikasi.merahBahaya,
            ),
            child: const Text('Ya, Logout'),
          ),
        ],
      ),
    );
    if (konfirmasi != true || !mounted) return;

    setState(() => _sedangLogout = true);

    final hasil = await LayananAuth.instansi.keluarOwner();
    if (!mounted) return;
    setState(() => _sedangLogout = false);

    if (hasil.tipe == TipeHasilAuth.butuhSyncDulu) {
      final tetapKeluar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Data Offline Belum Tersinkron'),
          content: Text(
            hasil.pesan ??
                'Masih ada data offline belum tersinkron. Sinkronkan sekarang agar data aman.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(
                foregroundColor: TemaAplikasi.merahBahaya,
              ),
              child: const Text('Tetap Logout'),
            ),
          ],
        ),
      );

      if (tetapKeluar == true) {
        await LayananAuth.instansi.keluarOwner(paksaAbaikanOffline: true);
        if (mounted) widget.saatLogoutBerhasil();
      }
      return;
    }

    widget.saatLogoutBerhasil();
  }

  void _tampilkanPesan(String pesan) {
    NotifikasiPopup.tampilkan(context, pesan);
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;
    final inisial = widget.profil.nama.trim().isNotEmpty
        ? widget.profil.nama.trim()[0].toUpperCase()
        : 'O';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Kartu Profil Owner
              KartuKontainer(
                anak: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: temaGelap
                          ? const Color(0xFF1E3A5F)
                          : TemaAplikasi.biruMuda,
                      child: Text(
                        inisial,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: temaGelap
                              ? const Color(0xFF60A5FA)
                              : TemaAplikasi.biruUtama,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.profil.nama,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.profil.email,
                            style: TextStyle(fontSize: 13, color: teksSekunder),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: temaGelap
                                  ? const Color(0xFF1E3A5F)
                                  : TemaAplikasi.biruMuda,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Owner (Super Admin)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: temaGelap
                                    ? const Color(0xFF60A5FA)
                                    : TemaAplikasi.biruUtama,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _dialogEditNama,
                      tooltip: 'Ubah Nama',
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Card 2: Pengaturan Terpadu (Keamanan, Sinkronisasi, Tema, & Informasi)
              KartuKontainer(
                padding: const EdgeInsets.symmetric(vertical: 8),
                anak: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.pin_outlined),
                      title: const Text(
                        'Ubah PIN Owner',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'PIN ${ConfigAplikasi.panjangPinOwner} digit untuk akses & otorisasi',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _dialogUbahPin,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        widget.sedangOnline
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        color: widget.sedangOnline
                            ? TemaAplikasi.hijauSukses
                            : TemaAplikasi.oranyePeringatan,
                      ),
                      title: const Text(
                        'Status Sinkronisasi Data',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${widget.sedangOnline ? "Online" : "Offline"} • Antrean: ${widget.jumlahPendingSync}\nTerakhir: ${_formatWaktuSync(widget.terakhirSync)}',
                      ),
                      isThreeLine: true,
                      trailing: TextButton(
                        onPressed: _sedangSync ? null : _jalankanSync,
                        child: _sedangSync
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Sinkronkan'),
                      ),
                    ),
                    const Divider(height: 1),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: TemaAplikasi.pengaturTema,
                      builder: (context, mode, _) {
                        final labelTema = mode == ThemeMode.light
                            ? 'Terang'
                            : (mode == ThemeMode.dark
                                ? 'Gelap'
                                : 'Ikuti Sistem');
                        return ListTile(
                          leading: const Icon(Icons.contrast_outlined),
                          title: const Text(
                            'Tema Aplikasi',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(labelTema),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _pilihTema,
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.support_agent_outlined),
                      title: const Text(
                        'Hubungi Customer Service',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('posappotw26@gmail.com'),
                      onTap: () => _tampilkanPesan(
                        'Kontak CS: posappotw26@gmail.com',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline_rounded),
                      title: const Text(
                        'Versi Aplikasi',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: Text(
                        'v${ConfigAplikasi.versiAplikasi}',
                        style: TextStyle(
                          color: teksSekunder,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Tombol Logout
              OutlinedButton.icon(
                onPressed: _sedangLogout ? null : _prosesLogout,
                style: OutlinedButton.styleFrom(
                  foregroundColor: TemaAplikasi.merahBahaya,
                  side: const BorderSide(
                    color: TemaAplikasi.merahBahaya,
                    width: 1.4,
                  ),
                ),
                icon: _sedangLogout
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout_rounded),
                label: const Text('Logout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
