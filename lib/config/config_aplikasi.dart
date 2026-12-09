/// Konfigurasi publik dan konstanta global aplikasi POS App.
/// Hanya menyimpan kredensial publik (tanpa Secret Key / Client Secret).
class ConfigAplikasi {
  ConfigAplikasi._();

  // Identitas aplikasi
  static const String namaAplikasi = 'OPOS';
  static const String taglineAplikasi = 'Point of Sale by OTW Computer Gusaha';
  static const String logoTemaTerang =
      'assets/image/Gemini_Generated_Image_8s1k6p8s1k6p8s1k.png';
  static const String logoTemaGelap =
      'assets/image/Gemini_Generated_Image_igodkoigodkoigod.png';
  static const String polaLatarAplikasi = 'assets/image/i-like-food.svg';
  static String logoUntukTema(bool temaGelap) =>
      temaGelap ? logoTemaGelap : logoTemaTerang;
  static const String versiAplikasi = '1.0.0';

  // Kredensial publik Supabase (sesuai docs/SETUP_SUPABASE.md)
  static const String supabaseUrl = 'https://ahphkskehhzqwnrtajvy.supabase.co';
  static const String supabasePublishableKey =
      'sb_publishable_465huJSqHb3glxehexePkA_vF0tWIxh';

  // Web Client ID Google Cloud (sesuai docs/SETUP_GOOGLE_CLOUD.md)
  static const String googleWebClientId =
      '426108628665-4h96frkcugc6ce1neeg9rr77rmv2jemr.apps.googleusercontent.com';

  // Batasan aturan bisnis (sesuai docs/ALUR_APLIKASI.md)
  static const int batasBrand = 3;
  static const int batasCabangPerBrand = 5;
  static const int batasSlotAktifStaff = 3;
  static const int batasSlotCutiStaff = 2;
  static const int panjangPinOwner = 6;
  static const int panjangPinStaff = 4;
  static const int panjangKodeCabang = 6;

  // Aturan keamanan PIN & Progressive Cooldown
  static const int batasGagalPin = 3;
  static const int kelipatanCooldownDetik = 15;
}
