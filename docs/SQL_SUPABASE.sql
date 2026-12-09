-- ============================================================================
-- SKRIP SQL LENGKAP POS APP — JALANKAN MANUAL DI SUPABASE SQL EDITOR
-- Mencakup seluruh tabel, Trigger, Row Level Security (RLS), Policy eksplisit,
-- dan RPC aman untuk Staff (Kode Cabang) & Layar Pelanggan (Mirror 2 Device).
-- ============================================================================

-- 1. FUNGSI TRIGGER OTOMATIS PERBARUI WAKTU UBAH
CREATE OR REPLACE FUNCTION public.perbarui_waktu_ubah()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.diperbarui_pada = now();
  RETURN NEW;
END;
$$;

-- ============================================================================
-- 2. TABEL PROFIL OWNER
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.profil_owner (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL UNIQUE,
  nama text NOT NULL DEFAULT '',
  foto_url text,
  pin_hash text,
  dibuat_pada timestamptz NOT NULL DEFAULT now(),
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS trigger_ubah_profil_owner ON public.profil_owner;
CREATE TRIGGER trigger_ubah_profil_owner
BEFORE UPDATE ON public.profil_owner
FOR EACH ROW EXECUTE FUNCTION public.perbarui_waktu_ubah();

ALTER TABLE public.profil_owner ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola profil sendiri" ON public.profil_owner;
CREATE POLICY "Owner kelola profil sendiri"
ON public.profil_owner FOR ALL TO authenticated
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);

-- ============================================================================
-- 3. TABEL BRAND (MAKS 3 PER OWNER)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.brand (
  id uuid PRIMARY KEY,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  nama text NOT NULL,
  kategori text NOT NULL DEFAULT 'Lainnya',
  status text NOT NULL DEFAULT 'aktif',
  dibuat_pada timestamptz NOT NULL DEFAULT now(),
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS trigger_ubah_brand ON public.brand;
CREATE TRIGGER trigger_ubah_brand
BEFORE UPDATE ON public.brand
FOR EACH ROW EXECUTE FUNCTION public.perbarui_waktu_ubah();

ALTER TABLE public.brand ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola brand sendiri" ON public.brand;
CREATE POLICY "Owner kelola brand sendiri"
ON public.brand FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 4. TABEL CABANG (MAKS 5 PER BRAND, KODE 6 KARAKTER UNIK)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.cabang (
  id uuid PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brand(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  nama text NOT NULL,
  alamat text NOT NULL DEFAULT '',
  telepon text NOT NULL DEFAULT '',
  kode_cabang text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'aktif',
  kode_diubah_pada timestamptz,
  dibuat_pada timestamptz NOT NULL DEFAULT now(),
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS trigger_ubah_cabang ON public.cabang;
CREATE TRIGGER trigger_ubah_cabang
BEFORE UPDATE ON public.cabang
FOR EACH ROW EXECUTE FUNCTION public.perbarui_waktu_ubah();

ALTER TABLE public.cabang ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola cabang sendiri" ON public.cabang;
CREATE POLICY "Owner kelola cabang sendiri"
ON public.cabang FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 5. TABEL PERANGKAT KASIR AKTIF PER CABANG (UNTUK INFO & LOGOUT PAKSA)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.perangkat_cabang (
  id text PRIMARY KEY,
  cabang_id uuid NOT NULL REFERENCES public.cabang(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  nama_kasir_aktif text,
  aktif boolean NOT NULL DEFAULT true,
  logout_paksa boolean NOT NULL DEFAULT false,
  terakhir_aktif timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.perangkat_cabang ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola perangkat cabang sendiri" ON public.perangkat_cabang;
CREATE POLICY "Owner kelola perangkat cabang sendiri"
ON public.perangkat_cabang FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 6. TABEL PRODUK (TANPA STOK, SWITCH TERSEDIA/HABIS + VARIAN JSON)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.produk (
  id uuid PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brand(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  nama text NOT NULL,
  kategori text NOT NULL DEFAULT 'Umum',
  harga_dasar integer NOT NULL DEFAULT 0,
  deskripsi text NOT NULL DEFAULT '',
  foto_base64 text,
  tersedia boolean NOT NULL DEFAULT true,
  status text NOT NULL DEFAULT 'aktif',
  varian_json jsonb NOT NULL DEFAULT '[]'::jsonb,
  cabang_ids jsonb NOT NULL DEFAULT '[]'::jsonb,
  dibuat_pada timestamptz NOT NULL DEFAULT now(),
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS trigger_ubah_produk ON public.produk;
CREATE TRIGGER trigger_ubah_produk
BEFORE UPDATE ON public.produk
FOR EACH ROW EXECUTE FUNCTION public.perbarui_waktu_ubah();

ALTER TABLE public.produk ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola produk sendiri" ON public.produk;
CREATE POLICY "Owner kelola produk sendiri"
ON public.produk FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 7. TABEL KARYAWAN (3 SLOT AKTIF + 2 SLOT CUTI PER CABANG)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.karyawan (
  id uuid PRIMARY KEY,
  cabang_id uuid NOT NULL REFERENCES public.cabang(id) ON DELETE CASCADE,
  brand_id uuid NOT NULL REFERENCES public.brand(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  nama text NOT NULL,
  email text NOT NULL DEFAULT '',
  pin_hash text NOT NULL,
  status text NOT NULL DEFAULT 'aktif',
  dibuat_pada timestamptz NOT NULL DEFAULT now(),
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS trigger_ubah_karyawan ON public.karyawan;
CREATE TRIGGER trigger_ubah_karyawan
BEFORE UPDATE ON public.karyawan
FOR EACH ROW EXECUTE FUNCTION public.perbarui_waktu_ubah();

ALTER TABLE public.karyawan ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola karyawan sendiri" ON public.karyawan;
CREATE POLICY "Owner kelola karyawan sendiri"
ON public.karyawan FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 8. TABEL DISKON
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.diskon (
  id uuid PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brand(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  nama text NOT NULL,
  tipe text NOT NULL DEFAULT 'persen',
  nilai integer NOT NULL DEFAULT 0,
  minimal_belanja integer NOT NULL DEFAULT 0,
  maksimal_potongan integer NOT NULL DEFAULT 0,
  aktif boolean NOT NULL DEFAULT true,
  status text NOT NULL DEFAULT 'aktif',
  cabang_ids jsonb NOT NULL DEFAULT '[]'::jsonb,
  dibuat_pada timestamptz NOT NULL DEFAULT now(),
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

DROP TRIGGER IF EXISTS trigger_ubah_diskon ON public.diskon;
CREATE TRIGGER trigger_ubah_diskon
BEFORE UPDATE ON public.diskon
FOR EACH ROW EXECUTE FUNCTION public.perbarui_waktu_ubah();

ALTER TABLE public.diskon ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola diskon sendiri" ON public.diskon;
CREATE POLICY "Owner kelola diskon sendiri"
ON public.diskon FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 9. TABEL PENGATURAN PEMBAYARAN & STRUK PER CABANG
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.pengaturan_bayar (
  cabang_id uuid PRIMARY KEY REFERENCES public.cabang(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  tunai_aktif boolean NOT NULL DEFAULT true,
  qris_aktif boolean NOT NULL DEFAULT false,
  qris_statis_payload text NOT NULL DEFAULT '',
  nama_merchant_qris text NOT NULL DEFAULT '',
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.pengaturan_bayar ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola pembayaran sendiri" ON public.pengaturan_bayar;
CREATE POLICY "Owner kelola pembayaran sendiri"
ON public.pengaturan_bayar FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

CREATE TABLE IF NOT EXISTS public.pengaturan_struk (
  cabang_id uuid PRIMARY KEY REFERENCES public.cabang(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  ukuran_kertas text NOT NULL DEFAULT '58mm',
  auto_print boolean NOT NULL DEFAULT false,
  tampil_logo boolean NOT NULL DEFAULT false,
  tampil_alamat boolean NOT NULL DEFAULT true,
  tampil_telepon boolean NOT NULL DEFAULT true,
  tampil_nama_kasir boolean NOT NULL DEFAULT true,
  tampil_footer boolean NOT NULL DEFAULT true,
  pesan_footer text NOT NULL DEFAULT 'Terima kasih telah berbelanja!',
  diperbarui_pada timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.pengaturan_struk ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola struk sendiri" ON public.pengaturan_struk;
CREATE POLICY "Owner kelola struk sendiri"
ON public.pengaturan_struk FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 10. TABEL TRANSAKSI, SHIFT KASIR, & NOTIFIKASI
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.transaksi (
  id uuid PRIMARY KEY,
  nomor_struk text NOT NULL,
  brand_id uuid NOT NULL REFERENCES public.brand(id) ON DELETE CASCADE,
  cabang_id uuid NOT NULL REFERENCES public.cabang(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  shift_id uuid,
  nama_kasir text NOT NULL,
  peran_kasir text NOT NULL DEFAULT 'owner',
  items_json jsonb NOT NULL DEFAULT '[]'::jsonb,
  subtotal integer NOT NULL DEFAULT 0,
  nama_diskon text,
  potongan_diskon integer NOT NULL DEFAULT 0,
  total_bayar integer NOT NULL DEFAULT 0,
  metode_bayar text NOT NULL DEFAULT 'tunai',
  uang_diterima integer NOT NULL DEFAULT 0,
  kembalian integer NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'selesai',
  alasan_void text,
  dibuat_pada timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.transaksi ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola transaksi sendiri" ON public.transaksi;
CREATE POLICY "Owner kelola transaksi sendiri"
ON public.transaksi FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

CREATE TABLE IF NOT EXISTS public.shift_kasir (
  id uuid PRIMARY KEY,
  cabang_id uuid NOT NULL REFERENCES public.cabang(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  karyawan_id uuid,
  nama_kasir text NOT NULL,
  peran text NOT NULL DEFAULT 'staff',
  waktu_mulai timestamptz NOT NULL DEFAULT now(),
  waktu_selesai timestamptz,
  status text NOT NULL DEFAULT 'aktif'
);

ALTER TABLE public.shift_kasir ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola shift sendiri" ON public.shift_kasir;
CREATE POLICY "Owner kelola shift sendiri"
ON public.shift_kasir FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

CREATE TABLE IF NOT EXISTS public.notifikasi (
  id uuid PRIMARY KEY,
  owner_id uuid NOT NULL REFERENCES public.profil_owner(id) ON DELETE CASCADE,
  brand_id uuid,
  cabang_id uuid,
  target_peran text NOT NULL DEFAULT 'owner',
  judul text NOT NULL,
  pesan text NOT NULL,
  tipe text NOT NULL DEFAULT 'info',
  sudah_dibaca boolean NOT NULL DEFAULT false,
  dibuat_pada timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.notifikasi ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Owner kelola notifikasi sendiri" ON public.notifikasi;
CREATE POLICY "Owner kelola notifikasi sendiri"
ON public.notifikasi FOR ALL TO authenticated
USING (auth.uid() = owner_id)
WITH CHECK (auth.uid() = owner_id);

-- ============================================================================
-- 11. FUNGSI RPC AMAN UNTUK STAFF (KODE CABANG) & LAYAR PELANGGAN
-- ============================================================================

-- A. Login HP Kasir dengan 6 karakter Kode Cabang
CREATE OR REPLACE FUNCTION public.masuk_dengan_kode_cabang(
  p_kode text,
  p_perangkat_id text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cabang public.cabang%ROWTYPE;
  v_brand public.brand%ROWTYPE;
BEGIN
  SELECT * INTO v_cabang
  FROM public.cabang
  WHERE UPPER(kode_cabang) = UPPER(TRIM(p_kode))
    AND status != 'dihapus'
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'Kode cabang tidak ditemukan');
  END IF;

  SELECT * INTO v_brand FROM public.brand WHERE id = v_cabang.brand_id;

  INSERT INTO public.perangkat_cabang (id, cabang_id, owner_id, aktif, logout_paksa, terakhir_aktif)
  VALUES (p_perangkat_id, v_cabang.id, v_cabang.owner_id, true, false, now())
  ON CONFLICT (id) DO UPDATE
  SET cabang_id = EXCLUDED.cabang_id,
      aktif = true,
      logout_paksa = false,
      terakhir_aktif = now();

  RETURN jsonb_build_object(
    'brand', to_jsonb(v_brand),
    'cabang', to_jsonb(v_cabang),
    'owner_id', v_cabang.owner_id,
    'produk', COALESCE((SELECT jsonb_agg(to_jsonb(p)) FROM public.produk p WHERE p.brand_id = v_brand.id AND p.status = 'aktif'), '[]'::jsonb),
    'karyawan', COALESCE((SELECT jsonb_agg(to_jsonb(k)) FROM public.karyawan k WHERE k.cabang_id = v_cabang.id AND k.status != 'dihapus'), '[]'::jsonb),
    'diskon', COALESCE((SELECT jsonb_agg(to_jsonb(d)) FROM public.diskon d WHERE d.brand_id = v_brand.id AND d.status = 'aktif'), '[]'::jsonb),
    'pengaturan_bayar', (SELECT to_jsonb(pb) FROM public.pengaturan_bayar pb WHERE pb.cabang_id = v_cabang.id),
    'pengaturan_struk', (SELECT to_jsonb(ps) FROM public.pengaturan_struk ps WHERE ps.cabang_id = v_cabang.id)
  );
END;
$$;

-- B. Cek status cabang & sinkronisasi Staff (deteksi hapus, logout paksa, & reset kode)
CREATE OR REPLACE FUNCTION public.staff_cek_status_cabang(
  p_cabang_id uuid,
  p_perangkat_id text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cabang public.cabang%ROWTYPE;
  v_brand public.brand%ROWTYPE;
  v_logout_paksa boolean := false;
BEGIN
  SELECT * INTO v_cabang FROM public.cabang WHERE id = p_cabang_id;
  IF NOT FOUND OR v_cabang.status = 'dihapus' THEN
    RETURN jsonb_build_object('status', 'dihapus');
  END IF;

  SELECT COALESCE(logout_paksa, false) INTO v_logout_paksa
  FROM public.perangkat_cabang
  WHERE id = p_perangkat_id;

  IF v_logout_paksa THEN
    RETURN jsonb_build_object('status', 'aktif', 'logout_paksa', true);
  END IF;

  UPDATE public.perangkat_cabang SET terakhir_aktif = now() WHERE id = p_perangkat_id;

  SELECT * INTO v_brand FROM public.brand WHERE id = v_cabang.brand_id;

  RETURN jsonb_build_object(
    'status', v_cabang.status,
    'kode_cabang', v_cabang.kode_cabang,
    'kode_diubah_pada', v_cabang.kode_diubah_pada,
    'logout_paksa', false,
    'brand', to_jsonb(v_brand),
    'cabang', to_jsonb(v_cabang),
    'owner_id', v_cabang.owner_id,
    'produk', COALESCE((SELECT jsonb_agg(to_jsonb(p)) FROM public.produk p WHERE p.brand_id = v_brand.id AND p.status = 'aktif'), '[]'::jsonb),
    'karyawan', COALESCE((SELECT jsonb_agg(to_jsonb(k)) FROM public.karyawan k WHERE k.cabang_id = v_cabang.id AND k.status != 'dihapus'), '[]'::jsonb),
    'diskon', COALESCE((SELECT jsonb_agg(to_jsonb(d)) FROM public.diskon d WHERE d.brand_id = v_brand.id AND d.status = 'aktif'), '[]'::jsonb),
    'pengaturan_bayar', (SELECT to_jsonb(pb) FROM public.pengaturan_bayar pb WHERE pb.cabang_id = v_cabang.id),
    'pengaturan_struk', (SELECT to_jsonb(ps) FROM public.pengaturan_struk ps WHERE ps.cabang_id = v_cabang.id)
  );
END;
$$;

-- C. Staff kirim transaksi offline ke Supabase
CREATE OR REPLACE FUNCTION public.staff_simpan_transaksi(
  p_cabang_id uuid,
  p_kode text,
  p_payload jsonb
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cabang public.cabang%ROWTYPE;
BEGIN
  SELECT * INTO v_cabang FROM public.cabang
  WHERE id = p_cabang_id AND UPPER(kode_cabang) = UPPER(TRIM(p_kode)) AND status != 'dihapus';
  IF NOT FOUND THEN RETURN false; END IF;

  INSERT INTO public.transaksi (
    id, nomor_struk, brand_id, cabang_id, owner_id, shift_id, nama_kasir, peran_kasir,
    items_json, subtotal, nama_diskon, potongan_diskon, total_bayar, metode_bayar,
    uang_diterima, kembalian, status, dibuat_pada
  ) VALUES (
    (p_payload->>'id')::uuid,
    p_payload->>'nomor_struk',
    v_cabang.brand_id,
    v_cabang.id,
    v_cabang.owner_id,
    NULLIF(p_payload->>'shift_id', '')::uuid,
    p_payload->>'nama_kasir',
    COALESCE(p_payload->>'peran_kasir', 'staff'),
    COALESCE(p_payload->'items_json', '[]'::jsonb),
    COALESCE((p_payload->>'subtotal')::integer, 0),
    p_payload->>'nama_diskon',
    COALESCE((p_payload->>'potongan_diskon')::integer, 0),
    COALESCE((p_payload->>'total_bayar')::integer, 0),
    COALESCE(p_payload->>'metode_bayar', 'tunai'),
    COALESCE((p_payload->>'uang_diterima')::integer, 0),
    COALESCE((p_payload->>'kembalian')::integer, 0),
    COALESCE(p_payload->>'status', 'selesai'),
    COALESCE((p_payload->>'dibuat_pada')::timestamptz, now())
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN true;
END;
$$;

-- D. Staff ubah status Tersedia / Habis produk
CREATE OR REPLACE FUNCTION public.staff_ubah_ketersediaan_produk(
  p_cabang_id uuid,
  p_kode text,
  p_produk_id uuid,
  p_tersedia boolean
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cabang public.cabang%ROWTYPE;
BEGIN
  SELECT * INTO v_cabang FROM public.cabang
  WHERE id = p_cabang_id AND UPPER(kode_cabang) = UPPER(TRIM(p_kode)) AND status != 'dihapus';
  IF NOT FOUND THEN RETURN false; END IF;

  UPDATE public.produk
  SET tersedia = p_tersedia, diperbarui_pada = now()
  WHERE id = p_produk_id AND brand_id = v_cabang.brand_id;

  RETURN true;
END;
$$;

-- E. Fitur darurat "Minta Kode" dari HP Kasir ke notifikasi Owner
-- Memverifikasi Nama Karyawan + PIN 4 digit terlebih dahulu sebelum membuat notifikasi Owner.
CREATE OR REPLACE FUNCTION public.minta_kode_cabang(
  p_cabang_id uuid,
  p_nama_karyawan text,
  p_pin text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_cabang public.cabang%ROWTYPE;
  v_karyawan public.karyawan%ROWTYPE;
BEGIN
  IF p_nama_karyawan IS NULL OR TRIM(p_nama_karyawan) = '' OR p_pin IS NULL OR LENGTH(TRIM(p_pin)) != 4 THEN
    RAISE EXCEPTION 'Nama dan PIN 4 digit karyawan wajib diisi';
  END IF;

  SELECT k.* INTO v_karyawan
  FROM public.karyawan k
  WHERE LOWER(TRIM(k.nama)) = LOWER(TRIM(p_nama_karyawan))
    AND k.status = 'aktif'
    AND (p_cabang_id IS NULL OR k.cabang_id = p_cabang_id)
    AND k.pin_hash = encode(
      digest(('pos_app_pin_v1:' || k.cabang_id::text || ':' || TRIM(p_pin))::bytea, 'sha256'),
      'hex'
    )
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Nama atau PIN karyawan tidak cocok';
  END IF;

  SELECT * INTO v_cabang
  FROM public.cabang
  WHERE id = v_karyawan.cabang_id AND status != 'dihapus';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cabang tidak ditemukan atau sudah dihapus';
  END IF;

  INSERT INTO public.notifikasi (id, owner_id, brand_id, cabang_id, target_peran, judul, pesan, tipe)
  VALUES (
    gen_random_uuid(),
    v_cabang.owner_id,
    v_cabang.brand_id,
    v_cabang.id,
    'owner',
    'Permintaan Kode Cabang',
    v_karyawan.nama ||
      CASE WHEN COALESCE(TRIM(v_karyawan.email), '') != '' THEN ' (' || TRIM(v_karyawan.email) || ')' ELSE '' END ||
      ' meminta Kode Cabang ' || v_cabang.nama || '.',
    'minta_kode'
  );

  RETURN true;
END;
$$;

-- F. Cek Kode Cabang untuk Mode Layar Pelanggan (Mirror 2 Device)
CREATE OR REPLACE FUNCTION public.cek_kode_layar_pelanggan(p_kode text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cabang public.cabang%ROWTYPE;
  v_brand public.brand%ROWTYPE;
BEGIN
  SELECT * INTO v_cabang FROM public.cabang
  WHERE UPPER(kode_cabang) = UPPER(TRIM(p_kode)) AND status != 'dihapus'
  LIMIT 1;

  IF NOT FOUND THEN RETURN '{}'::jsonb; END IF;
  SELECT * INTO v_brand FROM public.brand WHERE id = v_cabang.brand_id;

  RETURN jsonb_build_object(
    'cabang_id', v_cabang.id,
    'nama_brand', v_brand.nama,
    'nama_cabang', v_cabang.nama
  );
END;
$$;

-- Berikan izin eksekusi RPC ke anon & authenticated
GRANT EXECUTE ON FUNCTION public.masuk_dengan_kode_cabang(text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.staff_cek_status_cabang(uuid, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.staff_simpan_transaksi(uuid, text, jsonb) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.staff_ubah_ketersediaan_produk(uuid, text, uuid, boolean) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.minta_kode_cabang(uuid, text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cek_kode_layar_pelanggan(text) TO anon, authenticated;
